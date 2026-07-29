class MakeAlertRuleIdNullableOnAlerts < ActiveRecord::Migration[8.1]
  def change
    change_column_null :alerts, :alert_rule_id, true
  end
end
