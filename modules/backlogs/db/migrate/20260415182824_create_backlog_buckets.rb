# frozen_string_literal: true

class CreateBacklogBuckets < ActiveRecord::Migration[8.1]
  def change
    create_table :backlog_buckets do |t|
      t.string :name, null: false
      t.references :project, foreign_key: true, null: false

      t.timestamps
    end
  end
end
