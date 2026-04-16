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
# Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA 02110-1301, USA.
#
# See COPYRIGHT and LICENSE files for more details.
#++

module Wikis::Adapters::Providers::Internal::Queries
  class PageInfo
    def initialize(provider)
      @provider = provider
    end

    def call(identifier:)
      title = [
        "How to write wiki pages",
        "Technical specifications",
        "A brief introduction on how to write wiki page titles that are short enough to be memorable"
      ].sample

      # TODO: should this be returned as a Dry::Result or a ServiceResult or differently?
      Wikis::Adapters::Results::PageInfo.new(
        title: "#{@provider.name}: #{title} (#{identifier})",
        href: "#"
      )
    end
  end
end
