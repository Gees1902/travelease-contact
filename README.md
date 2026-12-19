# Travelease-Contact Project
### TravelEase Serverless Contact Form

### TravelEase is a serverless contact form built with AWS and Terraform. It replaces a basic mailto: link with a web form that allows customers to submit travel inquiries, receive a reference number, and get email confirmations and agency notifications via Amazon SES.

## Business Problem

TravelEase needed to replace a mailto link with a reliable inquiry workflow that provides:

- Standardized customer information
- Immediate submission confirmation and a reference number
- Secure inquiry storage
- Customer and business email notifications
- Monitoring for processing failures

## Architecture
![TravelEase AWS serverless contact form architecture](./TravelEase_Architecture.svg)


```mermaid
flowchart TD
    Browser["Customer browser"]
    CloudFront["CloudFront HTTPS website"]
    S3["Private S3 bucket"]
    API["API Gateway REST API"]
    Lambda["Lambda processor"]
    DB["DynamoDB inquiries"]
    SES["Amazon SES"]
    Customer["Customer inbox"]
    Business["TravelEase inbox"]
    Logs["CloudWatch logs and metrics"]
    Alarms["CloudWatch alarms"]
    SNS["SNS email alerts"]

    Browser -->|Load website| CloudFront
    CloudFront -->|Signed origin requests| S3
    Browser -->|POST inquiry| API
    API -->|Validate and invoke| Lambda
    Lambda -->|Save inquiry and email status| DB
    Lambda -->|Request emails| SES
    SES --> Customer
    SES --> Business
    Lambda --> Logs
    Logs -->|Email failure metric| Alarms
    Lambda -->|Unhandled error metric| Alarms
    Alarms --> SNS
```

Lambda runs outside a customer-managed VPC. Its execution role grants access to the required AWS services.

## Technology Stack

| Component | Technology |
|---|---|
| Frontend | HTML, CSS, JavaScript |
| Website hosting | Amazon S3 and CloudFront |
| API | Amazon API Gateway REST API |
| Processing | AWS Lambda, Node.js 24 |
| Storage | Amazon DynamoDB |
| Email | Amazon SES |
| Monitoring | CloudWatch and SNS |
| Infrastructure | Terraform |
| Local tools | VS Code, PowerShell, AWS CLI, npm |

## Submission Flow

1. The customer loads the website through CloudFront over HTTPS.
2. Browser validation checks required fields and input constraints.
3. JavaScript submits JSON to API Gateway.
4. API Gateway checks the request against a JSON schema.
5. Lambda validates inputs and checks the hidden spam-trap field.
6. Lambda generates a unique inquiry ID and saves the inquiry.
7. Lambda requests separate customer and business emails through SES.
8. Lambda records each email request's result in DynamoDB.
9. The form displays a confirmation and inquiry reference.

A successful form response means the inquiry was stored. It does not guarantee email delivery.

## Security Controls

- Private S3 bucket with all Block Public Access settings enabled
- CloudFront Origin Access Control restricted by distribution ARN
- HTTPS website delivery and API access
- S3 and DynamoDB encryption at rest
- DynamoDB point-in-time recovery
- Lambda role restricted to required DynamoDB operations and SES identities
- No AWS credentials in frontend code
- Browser, API Gateway, and Lambda input validation
- HTML escaping for email content
- Hidden honeypot field for basic spam filtering
- API throttling target of 2 requests per second with a burst limit of 5
- CORS restricted to the configured website origin
- CloudWatch log retention of 14 days

CORS controls browser access to responses. It does not authenticate callers or prevent direct API requests. The public API and basic honeypot are not comprehensive abuse protection.

## Project Structure

```text
travelease-contact/
├── frontend/
│   ├── index.html
│   ├── styles.css
│   └── script.js
├── infrastructure/
│   ├── main.tf
│   ├── iam.tf
│   ├── lambda.tf
│   ├── api.tf
│   ├── cors.tf
│   ├── deployment.tf
│   ├── variables.tf
│   ├── hosting.tf
│   ├── monitoring.tf
│   ├── terraform.tfvars       # Local configuration; excluded from Git
│   └── .terraform.lock.hcl
├── lambda/
│   ├── index.js
│   ├── package.json
│   └── package-lock.json
├── .gitignore
└── README.md
```

Generated dependencies, deployment ZIPs, Terraform state, and local configuration are excluded from Git.

## Prerequisites

- AWS account with appropriate deployment permissions
- Configured AWS CLI with my `gloria` profile 
- Terraform compatible with the project's version constraints
- Node.js and npm
- SES sender and test-recipient identities verified in `us-east-1`

Authenticate and verify the account:

```powershell
aws login --profile gloria
aws sts get-caller-identity --profile gloria --region us-east-1
```

The Terraform provider uses the `gloria` profile and `us-east-1`.

## Deployment

### 1. Install and package Lambda dependencies

From the project root:

```powershell
cd lambda
npm ci
node --check index.js
Compress-Archive -Path .\index.js, .\package.json, .\node_modules -DestinationPath ..\lambda.zip -Force
cd ..\infrastructure
```

Wait for ZIP creation to finish before running Terraform.

### 2. Review configuration

Update the SES identity ARNs in `iam.tf` and the sender and business addresses in `lambda.tf` for your environment.

Create `infrastructure/terraform.tfvars`:

```hcl
allowed_origin = "http://localhost:5500"
```
## Contact Form Preview

![TravelEase contact form running locally](./travelease-contact-form.webp.png)
This origin is for initial local testing. After CloudFront is deployed, replace it with the HTTPS CloudFront origin, without a trailing slash.

The implementation uses Terraform's local state by default. Protect the state files and retain them for future updates and cleanup.

### 3. Initialize and deploy

```powershell
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply
```

Review the plan before approving it.

The original build imported an existing Lambda log group:

```powershell
terraform import aws_cloudwatch_log_group.contact /aws/lambda/travelease-contact-handler
```

Import is needed only when that log group already exists and is not tracked by the current Terraform state. A fresh environment can create it through Terraform.

### 4. Configure the frontend endpoint

Retrieve the API URL:

```powershell
terraform output -raw contact_api_url
```

Set `API_URL` in `frontend/script.js` to the returned HTTPS URL.

### 5. Upload the frontend

From the infrastructure directory:

```powershell
$websiteBucket = terraform output -raw website_bucket_name

aws s3 cp ..\frontend\index.html "s3://$websiteBucket/index.html" --content-type "text/html" --profile gloria --region us-east-1

aws s3 cp ..\frontend\styles.css "s3://$websiteBucket/styles.css" --content-type "text/css" --profile gloria --region us-east-1

aws s3 cp ..\frontend\script.js "s3://$websiteBucket/script.js" --content-type "application/javascript" --profile gloria --region us-east-1
```

### 6. Set the hosted website origin

Retrieve the website URL:

```powershell
terraform output -raw website_url
```

Update `allowed_origin` in `terraform.tfvars` to that exact HTTPS origin, then run:

```powershell
terraform plan
terraform apply
```

Localhost submissions will no longer have browser CORS access after switching to the hosted origin.

### 7. Confirm monitoring notifications

Open the SNS subscription confirmation email for `travelease-monitoring-alerts` and confirm the subscription.

## Updating Lambda

After editing `lambda/index.js`, save the file, check its syntax, and rebuild the ZIP:

```powershell
cd lambda
node --check index.js
Compress-Archive -Path .\index.js, .\package.json, .\node_modules -DestinationPath ..\lambda.zip -Force
cd ..\infrastructure
terraform plan
terraform apply
```

Run these commands from the project root. Terraform detects package changes through `source_code_hash`.

## Inquiry Records

The DynamoDB partition key is `inquiryId`.

Records include:

- Inquiry ID and creation timestamp
- Customer name, email, and message
- Overall email processing status
- Per-recipient email request status
- SES message IDs for accepted requests

| Status | Meaning |
|---|---|
| `PENDING` | Inquiry saved; final email processing status has not been recorded |
| `ACCEPTED_BY_SES` | Both email requests were accepted by SES |
| `NEEDS_ATTENTION` | At least one email request failed |

An interrupted execution or failed status update can leave a record in `PENDING`.

SES acceptance does not prove delivery to an inbox. Inspect the customer and business entries in `emailResults` when investigating a failure.

## Monitoring

| Control | Purpose |
|---|---|
| Lambda `Errors` alarm | Detect unhandled function errors |
| `EmailRequestFailures` custom metric | Count new logs containing `Email request failed` |
| Email-failure alarm | Detect handled SES request failures |
| SNS topic and subscription | Deliver alarm notifications |
| 14-day log retention | Limit log storage duration |

Both alarms use a five-minute evaluation period and a threshold of at least one error.

The log metric filter processes new matching log events. It does not backfill historical failures.

## Validation Results

These results were observed during the guided lab build.

| Test | Observed result |
|---|---|
| Direct Lambda submission | Returned 201 and an inquiry ID |
| API submission | Returned confirmation and inquiry ID |
| Hosted form submission | Displayed confirmation and reference |
| Inquiry persistence | Matching DynamoDB record found |
| Customer and business emails | Both arrived |
| Email request status | `ACCEPTED_BY_SES` |
| Empty required fields | Browser blocked submission |
| Invalid email in browser | Browser blocked submission |
| Short message in browser | Browser blocked submission |
| Short message sent directly to API | API returned `Invalid request body` |
| Invalid email sent directly to API | Lambda returned `Enter a valid email address` |
| Nonempty hidden website field | API returned `Invalid request body` |
| SNS test publication | Test email arrived |
| Manual Lambda alarm-state test | Alarm notification email arrived |
| Email-failure filter sample test | One match for one sample event |
| Final Terraform plan | No changes |

The manual alarm-state test verified the notification path, not detection of an actual Lambda failure. The metric-filter sample test did not exercise the complete email-failure alarm pipeline.

## Troubleshooting

### CLI session expired

```powershell
aws login --profile gloria
```

### Browser cannot confirm submission

- Confirm `API_URL` contains the actual HTTPS endpoint, not a terminal command.
- Check that the browser origin matches `allowed_origin`.
- Inspect browser Console and Network errors.
- Check email and DynamoDB before resubmitting to avoid duplicates.

### Customer email failed

Inspect `emailResults` and Lambda logs:

```powershell
aws logs tail /aws/lambda/travelease-contact-handler --since 30m --format short --profile gloria --region us-east-1
```

During this build, the lowercase customer email identity required both an IAM policy update and SES verification. Use the precise identity ARN reported in authorization errors.

### Lambda syntax error

```powershell
node --check index.js
```

Correct the local file, rebuild the ZIP, and deploy through Terraform.

### Website updates are not visible

CloudFront can serve cached files. Allow the cache to expire or create an invalidation for the changed paths. A browser hard refresh alone may not bypass CloudFront's cache.

## Current Limitations

- SES sandbox restrictions prevent confirmations to arbitrary unverified customers.
- The current SES IAM policy lists specific lab identities and needs review before broader use.
- Email requests have no durable queue, automatic retry workflow, or reconciliation process.
- A saved inquiry can remain `PENDING` or `NEEDS_ATTENTION` until investigated.
- Repeated submissions can create duplicate inquiries; there is no backend idempotency mechanism.
- No staff-facing inquiry dashboard is included.
- Per-message delivery, bounce, and complaint tracking is not configured.
- Basic email syntax checks do not verify mailbox ownership or existence.
- Throttling and the honeypot provide limited abuse protection.
- Terraform state is local; a secured remote backend is not configured.
- Automated CI/CD and automated integration tests are not included.
- DynamoDB capacity alarms and API access logging are not configured.
- Data retention and deletion procedures need definition before real customer use.

## Future Improvements

- SES production access and domain-based sender authentication
- Durable email processing with retries and a dead-letter queue
- Scheduled reconciliation of pending and failed inquiries
- Idempotency to prevent duplicate submissions
- Delivery, bounce, and complaint event tracking
- Authenticated inquiry management dashboard
- Stronger abuse controls
- Secured remote Terraform state and CI/CD
- Additional operational alarms and tested recovery procedures

## Costs

Charges include API requests, Lambda execution, DynamoDB usage and recovery, SES messages, S3 storage and requests, CloudFront delivery, CloudWatch logs and alarms, custom metrics, and SNS notifications.

Usage-based services can incur charges while the project is deployed. This project does not include a billing budget or cost alert.

## Cleanup

Before cleanup, retain any inquiry data and evidence you need.

From the infrastructure directory, review:

```powershell
terraform plan -destroy
```

The website bucket must be empty before Terraform can delete it. After confirming the bucket name and that its files can be removed:

```powershell
$websiteBucket = terraform output -raw website_bucket_name
aws s3 rm "s3://$websiteBucket" --recursive --profile gloria --region us-east-1
terraform destroy
```

Review the destruction plan before approving it. These actions remove website files and Terraform-managed resources, including the inquiry table.

SES identities created manually in the console are not managed or removed by this Terraform configuration. Retain or remove them separately as appropriate.

### Lets Connect
### LinkedIn: https://www.linkedin.com/in/gloriapage-cloudsec/
### GitHub: https://github.com/Gees1902
### Email: gloriappage@gmail.com