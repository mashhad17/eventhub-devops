output "servers" { value = { for name, s in aws_instance.server : name => s.public_ip } }
output "instance_ids" { value = [for s in aws_instance.server : s.id] }
output "urls" {
  value = {
    app_docker_compose = "http://${aws_instance.server["app"].public_ip}:8080"
    app_kubernetes     = "http://${aws_instance.server["app"].public_ip}:30080"
    jenkins            = "http://${aws_instance.server["ci"].public_ip}:8081"
    sonarqube          = "http://${aws_instance.server["ci"].public_ip}:9000"
    grafana            = "http://${aws_instance.server["monitoring"].public_ip}:3000"
    prometheus         = "http://${aws_instance.server["monitoring"].public_ip}:9090"
    alertmanager       = "http://${aws_instance.server["monitoring"].public_ip}:9093"
  }
}
