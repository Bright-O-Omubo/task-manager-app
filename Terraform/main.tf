provider "aws" {
    region = "us-east-1"
}

resource "aws_vpc" "dev-vpc" {
    cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "app-subnet" {
    vpc_id = aws_vpc.dev-vpc.id
    cidr_block = "10.0.1.0/24"
    availability_zone = "us-east-1a"
}

resource "aws_subnet" "public-subnet-1" {
    vpc_id = aws_vpc.dev-vpc.id
    cidr_block = "10.0.2.0/24"
    availability_zone = "us-east-1b"
}

resource "aws_subnet" "public-subnet-2" {
    vpc_id = aws_vpc.dev-vpc.id
    cidr_block = "10.0.3.0/24"
    availability_zone = "us-east-1c"
}

resource "aws_eip" "eip" {
    domain = "vpc"
}

resource "aws_internet_gateway" "app-igw" {

    vpc_id = aws_vpc.dev-vpc.id
}

resource "aws_nat_gateway" "app-nat" {
    subnet_id = aws_subnet.public-subnet-1.id
    allocation_id = aws_eip.eip.id

    depends_on =  [ 
        aws_internet_gateway.app-igw
    ]
}

resource "aws_route_table" "app-rtb" {
    vpc_id = aws_vpc.dev-vpc.id

    route {
        cidr_block = "0.0.0.0/0"
        nat_gateway_id = aws_nat_gateway.app-nat.id
    }
}

resource "aws_route_table_association" "rtb-a" {
    subnet_id = aws_subnet.app-subnet.id
    route_table_id = aws_route_table.app-rtb.id
}

resource "aws_route_table" "public-rtb" {
    vpc_id = aws_vpc.dev-vpc.id

    route {
        cidr_block = "0.0.0.0/0"
        gateway_id = aws_internet_gateway.app-igw.id
    }
}

resource "aws_route_table_association" "pub-rtb-1" {
    subnet_id = aws_subnet.public-subnet-1.id
    route_table_id = aws_route_table.public-rtb.id
}

resource "aws_route_table_association" "pub-rtb-2" {
    subnet_id = aws_subnet.public-subnet-2.id
    route_table_id = aws_route_table.public-rtb.id
}

resource "aws_lb" "app-lb" {
    name = "app-lb"
    internal = false 
    load_balancer_type = "application"

    security_groups = [
        aws_security_group.alb-sg.id
    ]

    subnets = [

        aws_subnet.public-subnet-1.id,
        aws_subnet.public-subnet-2.id

    ]
}

resource "aws_security_group" "app-sg" {
    name = "app-sg" 
    vpc_id = aws_vpc.dev-vpc.id

    ingress {
        from_port = 5000
        to_port = 5000
        protocol = "tcp"
        security_groups = [
            aws_security_group.alb-sg.id
        ]
    }
    egress {
        from_port = 0
        to_port = 0 
        protocol = "-1"
        cidr_blocks = ["0.0.0.0/0"]
    }
}

resource "aws_security_group" "alb-sg" {
    name = "alb-sg" 
    vpc_id = aws_vpc.dev-vpc.id

    ingress {
        from_port = 80
        to_port = 80
        protocol = "tcp"
        cidr_blocks = ["0.0.0.0/0"]
    }

    egress {
        from_port = 0
        to_port = 0
        protocol = "-1"
        cidr_blocks = ["0.0.0.0/0"]
    }
}

resource "aws_lb_target_group" "alb-tg" {
    vpc_id = aws_vpc.dev-vpc.id
    port = 5000
    protocol = "HTTP"
    target_type = "instance"
}

resource "aws_lb_target_group_attachment" "tg-atch" {
    target_group_arn = aws_lb_target_group.alb-tg.arn 
    target_id = aws_instance.server-app.id
    port = 5000
   
}

resource "aws_lb_listener" "alb-lt" {
    load_balancer_arn = aws_lb.app-lb.id
    port = 80
    protocol = "HTTP"

    default_action {
        type = "forward"
        target_group_arn = aws_lb_target_group.alb-tg.arn 
    }
}

resource "aws_iam_role" "ec2-ssm-role" {
    name = "ec2-ssm-role"

    assume_role_policy = jsonencode ({
        Version = "2012-10-17"

        Statement = [
            
            {
                Effect =  "Allow"

                Principal = {
            
                    Service = "ec2.amazonaws.com"
                }
                Action = "sts:AssumeRole"
            }
        ]
        
    })
}

resource "aws_iam_role_policy_attachment" "policy-atch" {
    
    role = aws_iam_role.ec2-ssm-role.name

    policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "role-prof" {
    name = "role-prof"

    role  = aws_iam_role.ec2-ssm-role.name
}

data "aws_ami" "ami" {
    most_recent = true 
    owners = ["self"]

    filter  {
        name = "name"
        values = ["Devops-Jenkins"]
    }
}

resource "aws_instance" "server-app" {
    subnet_id = aws_subnet.app-subnet.id
    ami = data.aws_ami.ami.id
    instance_type = "t3.micro"

    vpc_security_group_ids = [
        aws_security_group.app-sg.id
    ]
    iam_instance_profile = aws_iam_instance_profile.role-prof.name
    associate_public_ip_address = false 
}