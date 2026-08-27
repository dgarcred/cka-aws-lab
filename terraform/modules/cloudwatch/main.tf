resource "aws_cloudwatch_log_group" "cluster" {
  name              = "/cka-lab/${var.name_prefix}"
  retention_in_days = var.log_retention_days

  tags = merge(var.tags, { Name = "${var.name_prefix}-logs" })
}

resource "aws_cloudwatch_metric_alarm" "status_check" {
  for_each = toset(var.instance_ids)

  alarm_name          = "${var.name_prefix}-${each.value}-status-check-failed"
  alarm_description   = "Falla el status check de la instancia ${each.value}"
  namespace           = "AWS/EC2"
  metric_name         = "StatusCheckFailed"
  statistic           = "Maximum"
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  period              = 60
  evaluation_periods  = 2
  treat_missing_data  = "notBreaching"

  dimensions = {
    InstanceId = each.value
  }

  tags = merge(var.tags, { Name = "${var.name_prefix}-${each.value}-status-check" })
}
