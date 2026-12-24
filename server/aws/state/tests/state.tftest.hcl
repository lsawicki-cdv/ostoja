mock_provider "aws" {
  override_during = plan

  mock_resource "aws_s3_bucket" {
    defaults = { id = "bucket-mock" }
  }
}

# Every input is set, so a real terraform.tfvars does not reach the tests.
variables {
  bucket = "example-bucket"
  region = "eu-north-1"
}

run "state_bucket" {
  command = plan

  assert {
    condition     = aws_s3_bucket.state.bucket == "example-bucket"
    error_message = "The bucket's name must come from the input."
  }

  assert {
    condition = (aws_s3_bucket_public_access_block.state.bucket == aws_s3_bucket.state.id
      && aws_s3_bucket_public_access_block.state.block_public_acls
      && aws_s3_bucket_public_access_block.state.block_public_policy
      && aws_s3_bucket_public_access_block.state.ignore_public_acls
    && aws_s3_bucket_public_access_block.state.restrict_public_buckets)
    error_message = "The bucket must block public access in all four ways."
  }

  assert {
    condition = (aws_s3_bucket_versioning.state.bucket == aws_s3_bucket.state.id
    && one(aws_s3_bucket_versioning.state.versioning_configuration).status == "Enabled")
    error_message = "The bucket must be versioned."
  }

  assert {
    condition = (aws_s3_bucket_server_side_encryption_configuration.state.bucket == aws_s3_bucket.state.id
      && one(one(aws_s3_bucket_server_side_encryption_configuration.state.rule
    ).apply_server_side_encryption_by_default).sse_algorithm == "AES256")
    error_message = "The bucket must be encrypted."
  }
}

# A second name, so that a name written into main.tf cannot pass.
run "other_bucket_name" {
  command = plan

  variables {
    bucket = "example-bucket-2"
  }

  assert {
    condition     = aws_s3_bucket.state.bucket == "example-bucket-2"
    error_message = "The bucket's name must come from the input."
  }
}
