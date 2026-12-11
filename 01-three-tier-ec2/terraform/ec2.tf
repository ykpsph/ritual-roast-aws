data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"]
  }

}
# launch template
resource "aws_launch_template" "app_lt" {
  name_prefix   = "${var.project_name}-lt"
  image_id      = data.aws_ami.amazon_linux.id
  instance_type = "t2.micro"

  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_profile.name
  }

  vpc_security_group_ids = [aws_security_group.web_app_sg.id]

  # inject dynamic values into user-data script
  user_data = base64encode(templatefile("${path.module}/../app/user-data.sh", {
    s3_bucket_name = aws_s3_bucket.sc-bucket.id
    secret_arn     = aws_db_instance.mysql.master_user_secret[0].secret_arn
    db_host        = aws_db_instance.mysql.address
    db_name        = var.db_name
    aws_region     = "eu-west-2"
  }))

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.project_name}-web-app"
    }
  }
}

# ASG in private Web subnets
resource "aws_autoscaling_group" "app_asg" {
  name                      = "${var.project_name}-asg"
  desired_capacity          = 2
  min_size                  = 2
  max_size                  = 4
  health_check_type         = "ELB"
  health_check_grace_period = 300

  vpc_zone_identifier = [
    aws_subnet.web_subnets["WebSubnet-01"].id,
    aws_subnet.web_subnets["WebSubnet-02"].id
  ]

  target_group_arns = [aws_lb_target_group.app_tg.arn]

  launch_template {
    id      = aws_launch_template.app_lt.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-asg"
    propagate_at_launch = true
  }

  # ensures RDS and S3 are ready before EC2 boots and runs user-data.sh
  depends_on = [
    aws_db_instance.mysql,
    aws_s3_bucket.sc-bucket,
    aws_nat_gateway.nat_gw
  ]
}