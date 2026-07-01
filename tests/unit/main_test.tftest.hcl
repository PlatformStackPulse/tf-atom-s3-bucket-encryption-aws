# -----------------------------------------------------------------------------
# Unit tests — tf-atom-s3-bucket-encryption-aws
#
# Run with a mocked AWS provider (no credentials, no network). Assertions are
# restricted to values that are KNOWN at plan time under a mock provider:
#   - tf-label id-element pass-throughs (namespace/stage/name)
#   - input pass-throughs surfaced as outputs (sse_algorithm, enabled)
#   - resource instance count via length(...)
#   - configured (non-computed) resource arguments (bucket, rule algorithm)
# The encryption-config resource's computed `id` is UNKNOWN under a mock
# provider, so it is never asserted on when the resource exists.
# -----------------------------------------------------------------------------

mock_provider "aws" {}

variables {
  # tf-label required id elements
  namespace = "eg"
  stage     = "test"
  name      = "thing"

  # module's own required input
  bucket_id = "eg-test-thing-bucket"
}

run "creates_when_enabled" {
  command = plan

  assert {
    condition     = output.enabled == true
    error_message = "enabled output should be true when the module is enabled"
  }

  assert {
    condition     = length(aws_s3_bucket_server_side_encryption_configuration.this) == 1
    error_message = "exactly one encryption configuration should be planned when enabled"
  }

  assert {
    condition     = output.sse_algorithm == "aws:kms"
    error_message = "sse_algorithm should default to aws:kms"
  }
}

run "honours_aes256_algorithm" {
  command = plan

  variables {
    sse_algorithm = "AES256"
  }

  assert {
    condition     = output.sse_algorithm == "AES256"
    error_message = "sse_algorithm output should reflect the AES256 input"
  }

  assert {
    condition = anytrue([
      for r in aws_s3_bucket_server_side_encryption_configuration.this[0].rule :
      anytrue([
        for d in r.apply_server_side_encryption_by_default : d.sse_algorithm == "AES256"
      ])
    ])
    error_message = "the planned rule should use the AES256 algorithm"
  }
}

run "passes_bucket_id_through" {
  command = plan

  assert {
    condition     = aws_s3_bucket_server_side_encryption_configuration.this[0].bucket == "eg-test-thing-bucket"
    error_message = "bucket_id should be passed through to the resource unchanged"
  }
}

run "disabled_creates_nothing" {
  command = plan

  variables {
    enabled = false
  }

  assert {
    condition     = output.enabled == false
    error_message = "enabled output should be false when disabled"
  }

  assert {
    condition     = length(aws_s3_bucket_server_side_encryption_configuration.this) == 0
    error_message = "no encryption configuration should be planned when disabled"
  }

  assert {
    condition     = output.id == null
    error_message = "id output should be null when the module is disabled"
  }
}
