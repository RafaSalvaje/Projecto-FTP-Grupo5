terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Cambia a eu-south-2 si trabajáis en la región de España
}

# Obtener la última AMI de Amazon Linux 2023
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"]
  }
}

# Security Group: SSH (22), FTP Control (21) y Rango Pasivo FTPS (30000-30100)
resource "aws_security_group" "ftps_sg" {
  name        = "sg-ftps-grupo5"
  description = "Permite SSH, FTPS puerto 21 y puertos pasivos"

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "FTP/FTPS Control"
    from_port   = 21
    to_port     = 21
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "FTPS Passive Ports"
    from_port   = 30000
    to_port     = 30100
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "sg-ftps-grupo5"
  }
}

# Instancia EC2 Amazon Linux 2023
resource "aws_instance" "ftp_server" {
  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = "t3.micro"
  key_name               = "vockey" # Sustituye por el nombre de tu Key Pair en AWS
  vpc_security_group_ids = [aws_security_group.ftps_sg.id]

  user_data = <<-EOF
              #!/bin/bash
              dnf update -y
              dnf install -y gcc make openssl-devel perl wget tar

              cd /usr/local/src
              wget https://github.com/proftpd/proftpd/archive/refs/tags/v1.3.8b.tar.gz
              tar -xzf v1.3.8b.tar.gz
              cd proftpd-1.3.8b

              ./configure --with-modules=mod_tls:mod_quotatab:mod_quotatab_file
              make
              make install

              cp contrib/ftpasswd /usr/local/bin/
              cp contrib/ftpquota /usr/local/bin/
              chmod +x /usr/local/bin/ftpasswd /usr/local/bin/ftpquota

              cat << 'SERVICE' > /etc/systemd/system/proftpd.service
              [Unit]
              Description=ProFTPD FTP Server
              After=network.target

              [Service]
              Type=forking
              ExecStart=/usr/local/sbin/proftpd
              ExecReload=/bin/kill -HUP $MAINPID
              PIDFile=/usr/local/var/proftpd.pid

              [Install]
              WantedBy=multi-user.target
              SERVICE

              systemctl daemon-reload
              EOF

  tags = {
    Name = "FTP-Server-Grupo5-dominipolt"
  }
}

# IP Elástica y asociación a la instancia
resource "aws_eip" "ftp_eip" {
  domain = "vpc"
  tags = {
    Name = "EIP-FTP-Grupo5"
  }
}

resource "aws_eip_association" "eip_assoc" {
  instance_id   = aws_instance.ftp_server.id
  allocation_id = aws_eip.ftp_eip.id
}