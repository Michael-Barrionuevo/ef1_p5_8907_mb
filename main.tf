provider "aws" {

  region = "us-east-1"
}

resource "aws_security_group" "mi-sg-ec2" {
  name        = "mi-security-group-terraform-ec2"
  description = "mi security group de ec2 para mi instancia en terraform"
  vpc_id      = "vpc-0b84169fb60e13145"
}

resource "aws_security_group" "mi-sg-elb" {
    name = "mi-security-group-terraform-elb"
    description = "mi security group de elb para mi instancia en terraform"
    vpc_id = "vpc-0b84169fb60e13145"
}

// reglas de entrada y salida de ec2 y elb
resource "aws_vpc_security_group_ingress_rule" "http_ingress_ec2" {
    security_group_id = aws_security_group.mi-sg-ec2.id
    referenced_security_group_id = aws_security_group.mi-sg-elb.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
  
}

resource "aws_vpc_security_group_egress_rule" "internet_egress_ec2"{
    security_group_id = aws_security_group.mi-sg-ec2.id
    ip_protocol = "-1"
    cidr_ipv4 = "0.0.0.0/0"
    
}


resource "aws_vpc_security_group_ingress_rule" "http_ingress_elb"{
    security_group_id = aws_security_group.mi-sg-elb.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80
    cidr_ipv4 = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "http_egress_elb" {
    security_group_id = aws_security_group.mi-sg-elb.id
    referenced_security_group_id = aws_security_group.mi-sg-ec2.id
    ip_protocol = "tcp"
    from_port = 80
    to_port = 80

}


// 3 instancias

resource "aws_instance" "mi-instancia-examen-ec2" {
  count                       = 3
  ami                         = "ami-000d209a4fc9822c4"
  instance_type               = "t2.micro"
  key_name                    = "mi-primera-llave-mb"
  vpc_security_group_ids      = [aws_security_group.mi-sg-ec2.id]
  user_data_replace_on_change = true
  depends_on                  = [aws_vpc_security_group_egress_rule.internet_egress_ec2]

 user_data = <<-EOF
    #!/bin/bash
    dnf update -y
    dnf install -y httpd
    dnf install -y git
    systemctl enable --now httpd

    cp -r ORIGEN/. DESTINO/
   echo "CONTENIDO" > /ruta/archivo.html
   git clone https://github.com/edison-89/app-web-cloud.git

    IP=$(hostname -I)
    USUARIO=$(whoami)
    HOSTNAME=$(hostname)
    FECHA=$(date)

    cat > /var/www/html/index.html <<HTML
    <!DOCTYPE html>
    <html lang="es">
    <head>
    <meta charset="UTF-8">
    <title>Mi primera instancia EC2</title>
    </head>
    <body>
    <h1>Bienvenidos a AWS</h1>
    <h1>IP: $IP</h1>
    <h1>Usuario: $USUARIO</h1>
    <h1>Hostname: $HOSTNAME</h1>
    <h1>Fecha: $FECHA</h1>
    </body>
    </html>
    HTML
  EOF


   
  
  

  tags = {
    Name = "mi-instancia-ec2-${count.index + 1}"
  }
}

// ALB
resource "aws_lb" "mi-alb" {
  name               = "mi-alb-terraform"
  
  internal           = false
  load_balancer_type = "application"
  ip_address_type = "ipv4"
  security_groups    = [aws_security_group.mi-sg-elb.id]
  subnets            = ["subnet-02461ae1724ccdaa5", "subnet-02851ef213fc9fa22", "subnet-0cbb30c8c9993816a", "subnet-01ba48e0623ab73b4", "subnet-085125de1deca47a7", "subnet-0565b042d93a9964a"] # subnets publicas del vpc

tags = {
  Name = "mi-alb-terraform"
}

}



resource "aws_lb_target_group" "mi-target-group" {
  name     = "mi-target-group-terraform"
  port     = 80 
  protocol = "HTTP"
  protocol_version = "HTTP1"
  target_type = "instance" 
  vpc_id = "vpc-0b84169fb60e13145" 
  load_balancing_algorithm_type = "round_robin" 
 
  health_check {
  
    enabled = true
   
    protocol = "HTTP"
    port = 80
    path = "/"
    interval = 30
    timeout = 5 
      healthy_threshold = 2 
      unhealthy_threshold = 2
    matcher = "200"
}
tags = {
  Name = "mi-target-group-terraform"
}
}

resource "aws_lb_target_group_attachment" "mi-target-group-attachment" {
  count = 3

  target_group_arn = aws_lb_target_group.mi-target-group.arn 
  
  target_id = aws_instance.mi-instancia-ec2[count.index].id
  
  port = 80
}


resource "aws_lb_listener" "mi-listener" {
  
  load_balancer_arn = aws_lb.mi-alb.arn
  
  port              = 80
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.mi-target-group.arn
  }
}
