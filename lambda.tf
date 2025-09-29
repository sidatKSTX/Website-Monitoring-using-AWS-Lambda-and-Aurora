# IAM Role for Lambda
resource "aws_iam_role" "lambda_role" {
  name = "website-monitoring-lambda-role-${local.postfix}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

# Inline policy for Lambda role
resource "aws_iam_role_policy" "lambda_inline_policy" {
  name = "lambda-inline-policy-${local.postfix}"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "dynamodb:*",
          "kinesis:*",
          "sns:*",
          "ec2:*",
          "logs:*"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_security_group" "lambda_sg" {
  name        = "lambda-security-group-${local.postfix}"
  description = "Security group for Lambda in VPC"
  vpc_id      = aws_vpc.aurora_vpc.id  # Replace with your VPC ID

  # Allow outbound traffic (required for database connection)
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group_rule" "aurora_allow_lambda" {
  type                     = "ingress"
  from_port                = 3306
  to_port                  = 3306
  protocol                 = "tcp"
  security_group_id        = aws_security_group.aurora_sg.id  # Aurora's security group
  source_security_group_id = aws_security_group.lambda_sg.id  # Lambda's security group
}

# Create Lambda Function
resource "aws_lambda_function" "website_monitoring_lambda" {
  function_name = "website-monitoring-lambda-${local.postfix}"
  role          = aws_iam_role.lambda_role.arn
  runtime       = "python3.9"
  handler       = "lambda_function.lambda_handler"
  memory_size   = 1280
  ephemeral_storage {
    size = 512
  }
  timeout       = 300  # 5 minutes

  filename         = "lambda.zip"  # Ensure lambda.zip exists in the same directory when running Terraform
  
  # Attach Lambda to the VPC
  vpc_config {
    subnet_ids         = [aws_subnet.private_subnet_1.id, aws_subnet.private_subnet_2.id]
    security_group_ids = [aws_security_group.lambda_sg.id]
  }

  environment {
    variables = {
      RDS_HOST           = aws_rds_cluster.aurora_cluster.endpoint  # Dynamically fetch RDS cluster endpoint
      RDS_USER           = "admin"
      RDS_PASSWORD       = "securepassword123"  # Consider using AWS Secrets Manager
      RDS_DB_NAME        = "logs"
      SNS_TOPIC_ARN      = aws_sns_topic.website_monitoring_alert.arn  # Dynamically fetch SNS Topic ARN
      DYNAMODB_TABLE_NAME = aws_dynamodb_table.website_monitoring_records.name  # Dynamically fetch DynamoDB table name
    }
  }

  depends_on = [
    aws_iam_role_policy.lambda_inline_policy
  ]
}
