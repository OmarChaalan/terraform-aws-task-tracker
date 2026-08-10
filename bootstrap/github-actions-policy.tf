resource "aws_iam_role_policy_attachment" "github_actions_power_user" {
  role       = aws_iam_role.github_actions.name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "github_actions_iam" {

  statement {
    sid    = "ManageTaskTrackerRoles"
    effect = "Allow"

    actions = [
      "iam:CreateRole",
      "iam:DeleteRole",
      "iam:GetRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:PutRolePolicy",
      "iam:GetRolePolicy",
      "iam:DeleteRolePolicy",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies",
      "iam:ListInstanceProfilesForRole",
      "iam:AttachRolePolicy",
      "iam:DetachRolePolicy"
    ]

    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.environment}-task-tracker-ec2-role",
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.environment}-task-tracker-ecs-execution-role",
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.environment}-task-tracker-ecs-task-role"
    ]
  }

  statement {
    sid    = "ManageTaskTrackerInstanceProfile"
    effect = "Allow"

    actions = [
      "iam:CreateInstanceProfile",
      "iam:DeleteInstanceProfile",
      "iam:GetInstanceProfile",
      "iam:AddRoleToInstanceProfile",
      "iam:RemoveRoleFromInstanceProfile",
      "iam:TagInstanceProfile",
      "iam:UntagInstanceProfile"
    ]

    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:instance-profile/${var.environment}-task-tracker-instance-profile"
    ]
  }

  statement {
    sid    = "PassTaskTrackerRoles"
    effect = "Allow"

    actions = [
      "iam:PassRole"
    ]

    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.environment}-task-tracker-ec2-role",
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.environment}-task-tracker-ecs-execution-role",
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.environment}-task-tracker-ecs-task-role"
    ]
  }
}

resource "aws_iam_policy" "github_actions_iam" {
  name        = "${var.environment}-task-tracker-github-actions-iam"
  description = "Allows GitHub Actions to manage the Task Tracker EC2 and ECS IAM resources"

  policy = data.aws_iam_policy_document.github_actions_iam.json

  tags = merge(local.common_tags, {
    Name = "${var.environment}-task-tracker-github-actions-iam"
  })
}

resource "aws_iam_role_policy_attachment" "github_actions_iam" {
  role       = aws_iam_role.github_actions.name
  policy_arn = aws_iam_policy.github_actions_iam.arn
}