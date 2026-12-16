# GitHub Actions deploy role for the OpsAgent pipeline (.opsagent/deploy.yml),
# environment prod, branch main. The GitHub OIDC provider is not managed here.

locals {
  github_oidc_provider = "arn:aws:iam::${var.account_id}:oidc-provider/token.actions.githubusercontent.com"
}

data "aws_iam_policy_document" "deploy_prod_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [local.github_oidc_provider]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    # The repo uses GitHub's immutable subject format; the name-based one is kept
    # in case that setting is reverted. Both bind to branch main only.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:zacknaviteq@346338069/calc@1444362044:ref:refs/heads/main",
        "repo:zacknaviteq/calc:ref:refs/heads/main",
      ]
    }
  }
}

resource "aws_iam_role" "deploy_prod" {
  name                 = "calc-k3s-deploy-prod"
  description          = "OpsAgent pipeline: deploy calc (main) to the k3s node"
  assume_role_policy   = data.aws_iam_policy_document.deploy_prod_trust.json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "deploy_prod" {
  statement {
    sid       = "EcrAuth"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "EcrPushCalc"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
    ]
    resources = ["arn:aws:ecr:${var.region}:${var.account_id}:repository/calc"]
  }

  statement {
    sid     = "RunDeployOnNode"
    actions = ["ssm:SendCommand"]
    resources = [
      "arn:aws:ec2:${var.region}:${var.account_id}:instance/${aws_instance.k3s.id}",
      "arn:aws:ssm:${var.region}::document/AWS-RunShellScript",
    ]
  }

  statement {
    sid       = "ReadDeployResult"
    actions   = ["ssm:GetCommandInvocation", "ssm:ListCommandInvocations"]
    resources = ["*"]
  }

  statement {
    sid       = "FindNode"
    actions   = ["ec2:DescribeInstances"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "deploy_prod" {
  name   = "deploy"
  role   = aws_iam_role.deploy_prod.name
  policy = data.aws_iam_policy_document.deploy_prod.json
}
