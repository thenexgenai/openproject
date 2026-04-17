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

RSpec.describe WorkPackage do
  describe "can't be both in backlog bucket and sprint" do
    shared_let(:project) { create(:project) }
    shared_let(:backlog_bucket) { create(:backlog_bucket, project:) }
    shared_let(:sprint) { create(:agile_sprint, project:) }

    context "when already in a backlog bucket" do
      let(:work_package) { create(:work_package, project:, backlog_bucket:) }

      it "fails validation when being added to sprint" do
        work_package.assign_attributes(sprint:)

        expect(work_package).not_to be_valid
        expect(work_package.errors[:base]).to include(/cannot be assigned to both a sprint and a backlog bucket/)
      end

      it "fails being added to sprint" do
        work_package.assign_attributes(sprint:)

        expect do
          work_package.save!(validate: false)
        end.to raise_error(ActiveRecord::CheckViolation)
      end

      it "allows changing backlog bucket" do
        work_package.update(backlog_bucket: create(:backlog_bucket, project:))
      end

      it "allows replacing backlog bucket with sprint" do
        work_package.update(backlog_bucket: nil, sprint:)
      end
    end

    context "when already in a sprint" do
      let(:work_package) { create(:work_package, project:, sprint:) }

      it "fails validation when being added to backlog bucket" do
        work_package.assign_attributes(backlog_bucket:)

        expect(work_package).not_to be_valid
        expect(work_package.errors[:base]).to include(/cannot be assigned to both a sprint and a backlog bucket/)
      end

      it "fails being added to backlog bucket" do
        work_package.assign_attributes(backlog_bucket:)

        expect do
          work_package.save!(validate: false)
        end.to raise_error(ActiveRecord::CheckViolation)
      end

      it "allows changing sprint" do
        work_package.update(sprint: create(:agile_sprint, project:))
      end

      it "allows replacing sprint with backlog bucket" do
        work_package.update(backlog_bucket:, sprint: nil)
      end
    end
  end

  describe "backlog bucket must belong to the same project" do
    shared_let(:project) { create(:project) }
    let(:other_project) { create(:project) }
    let(:work_package) { build(:work_package, project:, backlog_bucket:) }

    context "when backlog bucket belongs to the same project" do
      let(:backlog_bucket) { create(:backlog_bucket, project:) }

      it "is valid" do
        expect(work_package).to be_valid
      end
    end

    context "when backlog bucket belongs to a different project" do
      let(:backlog_bucket) { create(:backlog_bucket, project: other_project) }

      it "is invalid" do
        expect(work_package).not_to be_valid
        expect(work_package.errors[:backlog_bucket]).to include(/must belong to the same project/)
      end
    end

    context "when backlog bucket is nil" do
      let(:backlog_bucket) { nil }

      it "is valid" do
        expect(work_package).to be_valid
      end
    end
  end

  describe ".order_by_position" do
    let(:work_packages) { create_list(:work_package, 3) }

    it "sorts by position ascending and places NULL positions last" do
      work_packages.each_with_index do |wp, idx|
        position = idx == 0 ? nil : idx
        wp.update_columns(position:)
      end

      ordered_positions = described_class
                      .where(id: work_packages.map(&:id))
                      .order_by_position
                      .pluck(:position)
      expect(ordered_positions).to eq([1, 2, nil])
    end
  end

  describe "#backlogs_types" do
    it "returns all the ids of types that are configures to be considered backlogs types" do
      allow(Setting).to receive(:plugin_openproject_backlogs).and_return({ "story_types" => [1], "task_type" => 2 })

      expect(described_class.backlogs_types).to contain_exactly(1, 2)
    end

    it "returns an empty array if nothing is defined" do
      allow(Setting).to receive(:plugin_openproject_backlogs).and_return({})

      expect(described_class.backlogs_types).to eq([])
    end

    it "reflects changes to the configuration" do
      allow(Setting).to receive(:plugin_openproject_backlogs).and_return({ "story_types" => [1], "task_type" => 2 })
      expect(described_class.backlogs_types).to contain_exactly(1, 2)

      allow(Setting).to receive(:plugin_openproject_backlogs).and_return({ "story_types" => [3], "task_type" => 4 })
      expect(described_class.backlogs_types).to contain_exactly(3, 4)
    end
  end

  describe "#story" do
    shared_let(:project) { create(:project) }
    shared_let(:status) { create(:status) }
    shared_let(:story_type) { create(:type, name: "Story") }
    shared_let(:task_type) { create(:type, name: "Task") }

    before do
      allow(Setting).to receive(:plugin_openproject_backlogs).and_return({ "story_types" => [story_type.id],
                                                                           "task_type" => task_type.id })
    end

    context "for a WorkPackage" do
      let(:work_package) { build_stubbed(:work_package) }

      it "returns nil" do
        expect(work_package.story).to be_nil
      end
    end

    context "for a Story" do
      let(:story) { create(:story, project:, status:, type: story_type) }

      it "returns self" do
        expect(story.story).to eq(story)
      end
    end

    context "for a Task" do
      let(:parent_parent_story) { create(:story, project:, status:, type: story_type) }
      let(:parent_story) { create(:story, parent: parent_parent_story, project:, status:, type: story_type) }
      let(:task) { create(:task, parent: parent_story, project:, status:, type: task_type) }

      it "returns the closest WorkPackage ancestor being a Story" do
        expect(task.story).to eq(described_class.find(parent_story.id))

        # transform the parent_story into a task
        parent_story.update(type: task_type)

        # the returned story is now the grand parent
        expect(task.story).to eq(described_class.find(parent_parent_story.id))
      end
    end
  end
end
