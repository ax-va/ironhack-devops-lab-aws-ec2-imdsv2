# Submission

Fork URL: https://github.com/ax-va/ironhack-devops-lab-aws-ec2-imdsv2

## Files to commit

- [ ] `notes.md` with your commands and what you saw (optional)

## Questions

Answer in your own words. Where a question asks for output, paste it in a code block.

### Q1. Paste the command and the (redacted) output that fetched the role credentials from `169.254.169.254` with IMDSv1. Which three values did you get and what could you do with them from your laptop?

**Your answer:**

```console
$ curl -s http://169.254.169.254/latest/meta-data/iam/security-credentials/clippy-imds-role-dev-delor
ian
{
  "Code" : "Success",
  "LastUpdated" : "2026-12-10T14:33:19Z",
  "Type" : "AWS-HMAC",
  "AccessKeyId" : "***",
  "SecretAccessKey" : "***",
  "Token" : "***",
  "Expiration" : "2026-12-10T20:57:40Z"
}
```

The three temporary credentials I obtained were:

- `AccessKeyId` identifies the temporary AWS credentials.
- `SecretAccessKey` is used to sign AWS API requests.
- `Token` (Session Token) is required when using temporary AWS credentials.

Using these credentials from my laptop, 
I could authenticate to AWS as the assumed IAM role rather than my IAM user 
and perform AWS API operations permitted by that role.

The credentials could be used until their expiration, 
provided they remained valid and the required permissions were still granted. 
This demonstrates why exposed instance metadata is a security risk 
and why the principle of least privilege is important.

### Q2. Paste the `aws ec2 modify-instance-metadata-options` you used and the failed request afterwards. What is different about an IMDSv2 request, and why does a simple SSRF bug usually fail against it?

**Your answer:**

```console
$ aws ec2 modify-instance-metadata-options \
  --instance-id i-01*** \
  --http-tokens required \
  --http-put-response-hop-limit 1 \
  --http-endpoint enabled
{
    "InstanceId": "i-01***",
    "InstanceMetadataOptions": {
        "State": "pending",
        "HttpTokens": "required",
        "HttpPutResponseHopLimit": 1,
        "HttpEndpoint": "enabled",
        "HttpProtocolIpv6": "disabled",
        "InstanceMetadataTags": "disabled"
    }
}
```

Inside EC2 via SSH

401 Unauthorized

```console
$ curl -s -o /dev/null -w '%{http_code}\n' http://169.254.169.254/latest/meta-data/iam/security-credentials/
401
```

Unlike IMDSv1, which uses a simple HTTP GET request, IMDSv2 requires a session token. 
The client must first send an HTTP PUT request with the `X-aws-ec2-metadata-token-ttl-seconds` header to obtain a token. 
It must then include this token in subsequent GET requests using the `X-aws-ec2-metadata-token` header.

A simple SSRF vulnerability usually fails against IMDSv2 
because it often allows an attacker to control only the destination URL of a GET request, 
without the ability to send PUT requests or custom HTTP headers.

Additionally, setting the PUT response hop limit to 1 prevents the token response packet 
from passing through an additional IP routing hop.

However, IMDSv2 does not eliminate all SSRF risks, which is why least privilege remains important.

### Q3. Paste the output of `./verify.sh`. It must end with **ALL CHECKS PASSED**.

**Your answer:**

```console
$ ./verify.sh
Your handle (from your IAM user name): dev-delorian
== The server ==
PASS  one running server tagged lab=aws-ec2-imdsv2 and student=dev-delorian
PASS  IMDSv2 is REQUIRED (HttpTokens = required)
PASS  the hop limit is 1 (a container or a proxy one hop away cannot reach the metadata service)
PASS  the metadata service is still enabled (the role must keep working)
PASS  a role is attached through an instance profile
PASS  the role has no AWS managed policy (the broad AmazonS3ReadOnlyAccess is gone)
PASS  any permission it still has is narrow: no '*' in actions or resources (an empty policy is fine)
PASS  SSH (22) is allowed from one /32 address only
PASS  only ports 22 and 80 are open
== The attack, from inside the server ==
PASS  IMDSv1 (a plain GET, the way an SSRF bug makes it) is refused with 401
PASS  IMDSv2 (PUT for a token, then GET with the token) still works: 200
PASS  Clippy still answers on port 80

ALL CHECKS PASSED (12/12)
```

### Q4. **Tear down.** Paste the output of `./verify-teardown.sh`. It must end with **TEARDOWN VERIFIED**.

**Your answer:**

```console
$ ./verify.sh
Your handle (from your IAM user name): dev-delorian
== The server ==
PASS  one running server tagged lab=aws-ec2-imdsv2 and student=dev-delorian
PASS  IMDSv2 is REQUIRED (HttpTokens = required)
PASS  the hop limit is 1 (a container or a proxy one hop away cannot reach the metadata service)
PASS  the metadata service is still enabled (the role must keep working)
PASS  a role is attached through an instance profile
PASS  the role has no AWS managed policy (the broad AmazonS3ReadOnlyAccess is gone)
PASS  any permission it still has is narrow: no '*' in actions or resources (an empty policy is fine)
PASS  SSH (22) is allowed from one /32 address only
PASS  only ports 22 and 80 are open
== The attack, from inside the server ==
PASS  IMDSv1 (a plain GET, the way an SSRF bug makes it) is refused with 401
PASS  IMDSv2 (PUT for a token, then GET with the token) still works: 200
PASS  Clippy still answers on port 80

ALL CHECKS PASSED (12/12)
```

```console
$ ./teardown.sh
terminated i-01a78ab4ad81a573b
{
    "Return": true,
    "GroupId": "sg-0c628f2714c391abb"
}
deleted security group sg-0c628f2714c391abb
deleted key pair
deleted instance profile
deleted role
Now run ./verify-teardown.sh
```

```console
$ ./verify-teardown.sh
Checking account 686699774218, region us-east-1, handle dev-delorian
PASS  no running or stopped server tagged lab=aws-ec2-imdsv2 and student=dev-delorian
PASS  no security group clippy-imds-dev-delorian
PASS  no key pair clippy-imds-dev-delorian
PASS  no role or instance profile clippy-imds-role-dev-delorian
PASS  no clippy-imds.pem file left

TEARDOWN VERIFIED (5/5) in account 686699774218
```
