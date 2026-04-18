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

module Backlogs
  class BacklogComponent < ApplicationComponent
    include Primer::AttributesHelper
    include OpPrimer::ComponentHelpers
    include OpTurbo::Streamable
    include RbCommonHelper

    attr_reader :backlog, :project, :current_user

    delegate :sprint, :stories, to: :backlog

    def initialize(backlog:, project:, current_user: User.current, **system_arguments)
      super()

      @backlog = backlog
      @project = project
      @current_user = current_user

      @system_arguments = system_arguments
      @system_arguments[:id] = dom_id(backlog)
      @system_arguments[:list_arguments] = {
        id: "#{@system_arguments[:id]}-list",
        data: drop_target_config
      }
      @system_arguments[:padding] = :condensed
    end

    def wrapper_uniq_by
      backlog.sprint_id
    end

    private

    def folded?
      current_user.backlogs_preference(:versions_default_fold_state) == "closed"
    end

    def drop_target_config
      {
        generic_drag_and_drop_target: "container",
        target_id: "version:#{backlog.sprint_id}",
        target_allowed_drag_type: "story"
      }
    end

    def draggable_item_config(story)
      {
        generic_drag_and_drop_target: "item",
        draggable_id: story.id,
        draggable_type: "story",
        drop_url: move_legacy_backlogs_project_sprint_story_path(project, sprint, story)
      }
    end
  end
end
