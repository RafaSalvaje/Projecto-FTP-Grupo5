output "elastic_ip" {
  description = "IP Elastica para configurar en cdmon (ftp.cahir.cat)"
  value       = aws_eip.ftp_eip.public_ip
}