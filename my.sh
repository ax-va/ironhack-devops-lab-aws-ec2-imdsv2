### Part 0

Terminal A

```console
$ .lab/handle.sh
dev-delorian
```

```console
$ ./setup.sh
Your handle (from your IAM user name): dev-delorian
Server i-*** is running at 44.*** (SSH allowed from 176.*** only).
  ssh -i clippy-imds.pem -o IdentitiesOnly=yes ubuntu@44.***
Clippy needs a minute or two to install: http://44.***/healthz
```

```console
$ curl -i http://44.***/healthz
HTTP/1.1 200 OK
date: Thu, 10 Dec 2026 13:59:15 GMT
server: uvicorn
content-length: 57
content-type: application/json
x-request-id: f3***

{"status":"ok","version":"0.2.0","uptime_seconds":110.15}
```

```console
$ ssh -i clippy-imds.pem -o IdentitiesOnly=yes ubuntu@44.***ippy-imds.pem -o IdentitiesOnly=yes ubuntu@44.203.229.132
The authenticity of host '44.*** (44.***)' can't be established.
ED25519 key fingerprint is: SHA256:iy***
This key is not known by any other names.
Are you sure you want to continue connecting (yes/no/[fingerprint])? yes
Warning: Permanently added '44.***' (ED25519) to the list of known hosts.
Welcome to Ubuntu 24.04.5 LTS (GNU/Linux 7.0.0-1021-aws x86_64)

 * Documentation:  https://help.ubuntu.com
 * Management:     https://landscape.canonical.com
 * Support:        https://ubuntu.com/pro

 System information as of Thu Dec 10 14:01:00 UTC 2026

  System load:  0.03              Temperature:           -273.1 C
  Usage of /:   34.2% of 6.71GB   Processes:             123
  Memory usage: 33%               Users logged in:       0
  Swap usage:   0%                IPv4 address for ens5: 172.31.4.75

Expanded Security Maintenance for Applications is not enabled.

22 updates can be applied immediately.
22 of these updates are standard security updates.
To see these additional updates run: apt list --upgradable

1 additional security update can be applied with ESM Apps.
Learn more about enabling ESM Apps service at https://ubuntu.com/esm



The programs included with the Ubuntu system are free software;
the exact distribution terms for each program are described in the
individual files in /usr/share/doc/*/copyright.

Ubuntu comes with ABSOLUTELY NO WARRANTY, to the extent permitted by
applicable law.

To run a command as administrator (user "root"), use "sudo <command>".
See "man sudo_root" for details.

ubuntu@ip-172-31-4-75:~$ whoami
ubuntu
ubuntu@ip-172-31-4-75:~$ hostname
ip-172-31-4-75
ubuntu@ip-172-31-4-75:~$ 
```

```console
$ curl -i http://localhost/healthz
HTTP/1.1 200 OK
date: Thu, 10 Dec 2026 14:04:55 GMT
server: uvicorn
content-length: 57
content-type: application/json
x-request-id: 1a***

{"status":"ok","version":"0.2.0","uptime_seconds":449.68}
```

Terminal B

```console
$ curl -i http://44.***/healthz
HTTP/1.1 200 OK
date: Thu, 10 Dec 2026 14:09:06 GMT
server: uvicorn
content-length: 57
content-type: application/json
x-request-id: a5***

{"status":"ok","version":"0.2.0","uptime_seconds":701.64}
```

Q: `setup.sh` opened SSH to your public IP only (/32). 
What would have been wrong with `0.0.0.0/0`? 
What breaks the day your address changes, and how do you fix it without opening the world?

- Using `0.0.0.0/0` would allow SSH connections from any IPv4 address on the internet. 
- This would unnecessarily increase security risks and violate the principle of least privilege.
- If my public IP address changes, I will no longer be able to establish new SSH connections 
because the Security Group still allows only my old IP address.
- To fix this, I would update the inbound SSH rule in my Security Group 
with my new public IP address using the `/32` CIDR notation and remove the old IP address.

### Act 1: Be the attacker

```console
ssh -i clippy-imds.pem -o IdentitiesOnly=yes ubuntu@44.203.229.132
```

#### IMDSv1

```console
$ curl -s http://169.254.169.254/latest/meta-data/iam/security-credentials/
clippy-imds-role-dev-delorian
```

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
$ exit
```

```console
export AWS_ACCESS_KEY_ID="***"
export AWS_SECRET_ACCESS_KEY="***"
export AWS_SESSION_TOKEN="***"
```

```console
$ aws sts get-caller-identity
{
    "UserId": "AR***:i-01***",
    "Account": "68***",
    "Arn": "arn:aws:sts::68***:assumed-role/clippy-imds-role-dev-delorian/i-01***"
}
```

```console
$ aws s3 ls
***
```

```console
$ unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
```

```console
$ aws sts get-caller-identity
{
    "UserId": "AI***",
    "Account": "68***",
    "Arn": "arn:aws:iam::68***:user/dev-delorian"
}
```

Q: What could the attacker do with the role as it was created (`AmazonS3ReadOnlyAccess`)? 
What if the developers had given the role `AdministratorAccess` "to make it work"?

- With `AmazonS3ReadOnlyAccess`, an attacker could list S3 buckets 
and read accessible objects, potentially exposing sensitive information. 
- However, the role would not allow modifying or deleting those objects.

- With `AdministratorAccess`, the potential impact would be much greater 
because the role would have broad permissions across AWS services.

- This demonstrates why developers should follow the *principle of least privilege* 
and grant applications only the permissions they actually need.

### Act 2: Close the hole (three layers)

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

```console
$ aws iam list-attached-role-policies \
  --role-name clippy-imds-role-dev-delorian
{
    "AttachedPolicies": [
        {
            "PolicyName": "AmazonS3ReadOnlyAccess",
            "PolicyArn": "arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess"
        }
    ]
}
```

```console
$ aws iam detach-role-policy \
  --role-name clippy-imds-role-dev-delorian \
  --policy-arn arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess
```

```console
$ aws iam list-attached-role-policies \
  --role-name clippy-imds-role-dev-delorian
{
    "AttachedPolicies": []
}
```

Terminal A inside EC2 via SSH

401 Unauthorized

```console
$ curl -s -o /dev/null -w '%{http_code}\n' http://169.254.169.254/latest/meta-data/iam/security-credentials/
401
```

```console
$ TOKEN=$(curl -s -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 60")
$ curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/iam/security-credentials/
clippy-imds-role-dev-delorian
```

Q: Why do the AWS SDKs and the CLI keep working on the same server? (They do the PUT for you.) 
What would break if you had set the hop limit to 1 on a server that runs your app in Docker containers? 
When would you set it to 2 on purpose?

- Modern AWS SDKs and the AWS CLI support IMDSv2 natively. 
- They automatically send a PUT request to obtain a session token 
and include that token in subsequent GET requests to retrieve temporary IAM role credentials.

- With a hop limit of 1, applications running in Docker containers 
with bridge networking may fail to receive the IMDSv2 token 
because the additional network hop decrements the response packet's TTL to zero. 
- As a result, applications relying on instance role credentials may lose access to AWS services.

- A hop limit of 2 should be configured 
when containerized applications legitimately need access to IMDSv2 
through an additional network hop.

Part 3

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

### Teardown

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

