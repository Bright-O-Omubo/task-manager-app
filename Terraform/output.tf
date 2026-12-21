
output "instance_id" {
  
  value = aws_instance.server-app.id
}
output "private-ip" {
  value = aws_instance.server-app.private_ip
}