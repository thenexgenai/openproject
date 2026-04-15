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

require "spec_helper"

RSpec.describe WorkPackage::SemanticIdentifier do
  let(:project) { create(:project, identifier: "MYPROJ") }
  # Creating a WP in alphanumeric mode auto-registers it: gets sequence_number 1 and entry "MYPROJ-1".
  let(:work_package) { create(:work_package, project:) }

  before do
    allow(Setting::WorkPackageIdentifier).to receive_messages(semantic?: true, classic?: false)
    work_package
  end

  describe "after_create registration" do
    it "assigns a sequence number" do
      expect(work_package.reload.sequence_number).to eq(1)
    end

    it "sets identifier on the work package" do
      expect(work_package.reload.identifier).to eq("MYPROJ-1")
    end

    it "creates a registry entry for the initial identifier" do
      expect(work_package.semantic_aliases.pluck(:identifier)).to contain_exactly("MYPROJ-1")
    end

    it "increments the counter for each successive WP" do
      wp2 = create(:work_package, project:)
      expect(wp2.reload.sequence_number).to eq(2)
      expect(wp2.reload.identifier).to eq("MYPROJ-2")
    end
  end

  describe "WorkPackage.find" do
    context "with a numeric id" do
      it "finds by primary key" do
        expect(WorkPackage.find(work_package.id)).to eq(work_package)
      end

      it "raises RecordNotFound for unknown numeric id" do
        expect { WorkPackage.find(9_999_999) }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    context "with a numeric string" do
      it "falls through to standard AR find" do
        expect(WorkPackage.find(work_package.id.to_s)).to eq(work_package)
      end

      it "strips whitespace before dispatching" do
        expect(WorkPackage.find(" #{work_package.id} ")).to eq(work_package)
      end
    end

    context "with a semantic identifier string" do
      it "resolves via the semantic identifier" do
        expect(WorkPackage.find("MYPROJ-1")).to eq(work_package)
      end

      it "raises RecordNotFound for unknown semantic id" do
        expect { WorkPackage.find("MYPROJ-999") }.to raise_error(ActiveRecord::RecordNotFound)
      end

      it "resolves via historic alias" do
        WorkPackageSemanticAlias.create!(identifier: "OLDPROJ-1", work_package:)
        expect(WorkPackage.find("OLDPROJ-1")).to eq(work_package)
      end
    end

    context "with multiple ids" do
      let(:work_package2) { create(:work_package, project:) }

      it "delegates to standard AR find for numeric ids" do
        expect(WorkPackage.find([work_package.id, work_package2.id])).to contain_exactly(work_package, work_package2)
      end

      it "raises ArgumentError for multiple semantic ids" do
        expect { WorkPackage.find("MYPROJ-1", "MYPROJ-2") }
          .to raise_error(ArgumentError, /multi-argument find is not yet supported/)
      end

      it "raises ArgumentError for mixed numeric and semantic ids" do
        expect { WorkPackage.find([work_package.id, "MYPROJ-2"]) }
          .to raise_error(ArgumentError, /multi-argument find is not yet supported/)
      end
    end

    context "with visibility scoping" do
      let(:member_user) { create(:user, member_with_permissions: { project => [:view_work_packages] }) }
      let(:non_member_user) { create(:user) }

      it "respects the scope for semantic ids" do
        expect(WorkPackage.visible(member_user).find("MYPROJ-1")).to eq(work_package)
      end

      it "raises RecordNotFound when the user cannot see it" do
        expect { WorkPackage.visible(non_member_user).find("MYPROJ-1") }
          .to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end

  describe "WorkPackage.exists?" do
    context "with a numeric id" do
      it "returns true for existing record" do
        expect(WorkPackage.exists?(work_package.id)).to be true
      end

      it "returns false for non-existing record" do
        expect(WorkPackage.exists?(9_999_999)).to be false
      end
    end

    context "with a numeric string" do
      it "falls through to standard AR exists?" do
        expect(WorkPackage.exists?(work_package.id.to_s)).to be true
      end
    end

    context "with a semantic identifier string" do
      it "checks the identifier column" do
        expect(WorkPackage.exists?("MYPROJ-1")).to be true
      end

      it "returns false for unknown semantic id" do
        expect(WorkPackage.exists?("MYPROJ-999")).to be false
      end

      it "checks the alias table for historical identifiers" do
        WorkPackageSemanticAlias.create!(identifier: "OLDPROJ-1", work_package:)
        expect(WorkPackage.exists?("OLDPROJ-1")).to be true
      end
    end

    context "with hash conditions" do
      it "passes through to standard AR exists?" do
        expect(WorkPackage.exists?(subject: work_package.subject)).to be true
      end
    end
  end

  describe "WorkPackage.find_by" do
    context "with id: keyword and semantic identifier" do
      it "resolves via the semantic identifier" do
        expect(WorkPackage.find_by(id: "MYPROJ-1")).to eq(work_package)
      end

      it "returns nil for unknown semantic id" do
        expect(WorkPackage.find_by(id: "MYPROJ-999")).to be_nil
      end

      it "resolves via historic alias" do
        WorkPackageSemanticAlias.create!(identifier: "OLDPROJ-1", work_package:)
        expect(WorkPackage.find_by(id: "OLDPROJ-1")).to eq(work_package)
      end
    end

    context "with id: keyword and numeric string" do
      it "falls through to standard AR find_by" do
        expect(WorkPackage.find_by(id: work_package.id.to_s)).to eq(work_package)
      end
    end

    context "with non-id keywords" do
      it "passes through to standard AR find_by" do
        expect(WorkPackage.find_by(subject: work_package.subject)).to eq(work_package)
      end
    end

    context "with multiple keywords including id:" do
      it "passes through to standard AR find_by" do
        expect(WorkPackage.find_by(id: work_package.id, project: project)).to eq(work_package)
      end
    end

    context "with an unparseable semantic string" do
      it "returns nil" do
        expect(WorkPackage.find_by(id: "not-an-identifier!")).to be_nil
      end
    end

    context "when identifier differs but an alias row exists" do
      it "resolves via the alias table" do
        work_package.update_columns(identifier: "OTHER-99")
        expect(WorkPackage.find_by(id: "MYPROJ-1")).to eq(work_package)
      end
    end

    context "with visibility scoping" do
      let(:member_user) { create(:user, member_with_permissions: { project => [:view_work_packages] }) }
      let(:non_member_user) { create(:user) }

      it "respects the scope for semantic ids" do
        expect(WorkPackage.visible(member_user).find_by(id: "MYPROJ-1")).to eq(work_package)
      end

      it "returns nil when the user cannot see it" do
        expect(WorkPackage.visible(non_member_user).find_by(id: "MYPROJ-1")).to be_nil
      end

      it "also scopes numeric lookup" do
        expect(WorkPackage.visible(non_member_user).find_by(id: work_package.id.to_s)).to be_nil
      end
    end
  end

  # rubocop:disable Rails/FindById -- testing find_by! override specifically, not suggesting find()
  describe "WorkPackage.find_by!" do
    context "with id: keyword and semantic identifier" do
      it "resolves via the semantic identifier" do
        expect(WorkPackage.find_by!(id: "MYPROJ-1")).to eq(work_package)
      end

      it "raises RecordNotFound for unknown semantic id" do
        expect { WorkPackage.find_by!(id: "MYPROJ-999") }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    context "with non-id keywords" do
      it "passes through to standard AR find_by!" do
        expect(WorkPackage.find_by!(subject: work_package.subject)).to eq(work_package)
      end
    end
  end
  # rubocop:enable Rails/FindById

  describe "#display_id" do
    context "when semantic mode is active",
            with_flag: { semantic_work_package_ids: true },
            with_settings: { work_packages_identifier: "semantic" } do
      it "returns the semantic identifier" do
        expect(work_package.display_id).to eq("MYPROJ-1")
      end
    end

    context "when semantic mode is active but identifier is nil",
            with_flag: { semantic_work_package_ids: true },
            with_settings: { work_packages_identifier: "semantic" } do
      before { work_package.update_columns(identifier: nil) }

      it "falls back to the numeric id" do
        expect(work_package.display_id).to eq(work_package.id)
      end
    end

    context "when semantic mode is not active",
            with_flag: { semantic_work_package_ids: false } do
      it "returns the numeric id" do
        expect(work_package.display_id).to eq(work_package.id)
      end
    end
  end

  describe "#formatted_id" do
    context "when semantic mode is active",
            with_flag: { semantic_work_package_ids: true },
            with_settings: { work_packages_identifier: "semantic" } do
      it "returns the semantic identifier without hash prefix" do
        expect(work_package.formatted_id).to eq("MYPROJ-1")
      end
    end

    context "when semantic mode is active but identifier is nil",
            with_flag: { semantic_work_package_ids: true },
            with_settings: { work_packages_identifier: "semantic" } do
      before { work_package.update_columns(identifier: nil) }

      it "falls back to hash-prefixed numeric id" do
        expect(work_package.formatted_id).to eq("##{work_package.id}")
      end
    end

    context "when semantic mode is not active",
            with_flag: { semantic_work_package_ids: false } do
      it "returns hash-prefixed numeric id" do
        expect(work_package.formatted_id).to eq("##{work_package.id}")
      end
    end
  end

  describe "#allocate_and_register_semantic_id" do
    let(:project) { create(:project, identifier: "PROJ", wp_sequence_counter: 0) }
    let(:target_project) { create(:project, identifier: "OTHER", wp_sequence_counter: 0) }

    before do
      work_package.update_columns(project_id: target_project.id)
    end

    it "preserves the old identifier as a historical alias (written at creation)" do
      work_package.allocate_and_register_semantic_id
      expect(WorkPackageSemanticAlias.find_by(identifier: "PROJ-1")).to be_present
    end

    it "updates sequence_number and identifier to the target project's values" do
      work_package.allocate_and_register_semantic_id
      expect(work_package.reload.sequence_number).to eq(1)
      expect(work_package.reload.identifier).to eq("OTHER-1")
    end

    it "adds the new identifier to the alias table" do
      work_package.allocate_and_register_semantic_id
      expect(WorkPackageSemanticAlias.find_by(identifier: "OTHER-1")).to be_present
    end
  end
end
