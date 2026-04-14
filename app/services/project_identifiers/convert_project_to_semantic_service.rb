# frozen_string_literal: true

#-- copyright
# OpenProject is an open source project management software.
# Copyright (C) the OpenProject GmbH
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License version 3.
#
# OpenProject is a fork of ChiliProject, which is a fork of Redmine. The copyright follows:
# Copyright (C) 2006-2013 Jean-Philippe Lang
# Copyright (C) 2010-2013 the ChiliProject Team
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program; if not, write to the Free Software
# Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.
#
# See COPYRIGHT and LICENSE files for more details.
#++

module ProjectIdentifiers
  # Brings a single project fully up to date for semantic identifier mode:
  #
  # 1. Fixes the project identifier if it is not in valid semantic format.
  # 2. Rewrites stale WP identifiers whose prefix no longer matches the project.
  # 3. Assigns sequence numbers to WPs that have none yet.
  # 4. Seeds the alias table for all historical project identifier prefixes.
  class ConvertProjectToSemanticService
    def initialize(project)
      @project = project
    end

    def call
      ApplicationRecord.transaction do
        fix_identifier_if_needed
        reset_stale_identifiers
        backfill_missing_ids
        seed_alias_table
      end
    end

    private

    attr_reader :project

    def fix_identifier_if_needed
      # Pure format check — no DB queries. nil means the identifier is fine.
      return unless WorkPackages::IdentifierAutofix::ProblematicIdentifiers.new
                      .format_error_reason(project.identifier)

      # Serialize all concurrent identifier assignments with a transaction-level
      # advisory lock. The lock is automatically released when the outer
      # ApplicationRecord.transaction commits, so the next job waiting on it
      # always reads a fully up-to-date exclusion set and can never generate a
      # duplicate. Without this, parallel jobs can read the same exclusion set
      # before any of them commits, then all pick the same candidate.
      OpenProject::Mutex.with_advisory_lock(
        Project, "semantic_identifier_generation", transaction: true
      ) do
        assign_semantic_identifier
      end
    end

    def assign_semantic_identifier
      # Re-instantiate inside the lock so the exclusion set reflects all
      # identifiers committed since this job started.
      detector  = WorkPackages::IdentifierAutofix::ProblematicIdentifiers.new
      generator = WorkPackages::IdentifierAutofix::ProjectIdentifierSuggestionGenerator

      # Prefer restoring the project's last known semantic identifier (from
      # FriendlyId history) so that existing WP identifiers remain valid and
      # aliases need no update. Fall back to generating a fresh suggestion.
      new_identifier = project.previous_semantic_identifier ||
                       generator.suggest_identifier(project.name, exclude: detector.exclusion_set)

      raise "Generated identifier is blank for project #{project.id}" if new_identifier.blank?

      project.identifier = new_identifier
      project.save!(validate: false)
    end

    def reset_stale_identifiers
      # Fix WPs whose identifier does not exactly match the expected semantic identifier
      #   (caused by renames or cross-project moves in classic mode)
      WorkPackage
        .where(project:)
        .where.not(sequence_number: nil)
        .where("identifier IS DISTINCT FROM (? || '-' || sequence_number::text)", project.identifier)
        .update_all(identifier: nil, sequence_number: nil)
    end

    def backfill_missing_ids
      WorkPackage.where(project:, sequence_number: nil).find_each do |wp|
        # TOOO: optimize via bulk allocation
        seq, identifier = project.allocate_wp_semantic_identifier!
        wp.update_columns(sequence_number: seq, identifier:)
      end
    end

    def seed_alias_table
      slug_prefixes = project.slugs.pluck(:slug)
      return if slug_prefixes.empty?

      WorkPackage.where(project:).where.not(sequence_number: nil).in_batches do |batch|
        alias_rows = batch.pluck(:id, :sequence_number)
                          .product(slug_prefixes)
                          .map { |(wp_id, seq), prefix| { identifier: "#{prefix}-#{seq}", work_package_id: wp_id } }
        WorkPackageSemanticAlias.upsert_rows(alias_rows)
      end
    end
  end
end
