# Terraform — Serverless Infrastructure as Code

[← Back to the Project 3 README](../README.md)

This folder rebuilds the [serverless architecture](../README.md) **entirely with Terraform**, written by hand instead of clicking through the console. The goal is a reproducible stack: `terraform apply` creates it, `terraform destroy` removes it, and every resource is described in code.

![Terraform](https://img.shields.io/badge/Terraform-%E2%89%A5%201.10-7B42BC?logo=terraform&logoColor=white)
![AWS provider](https://img.shields.io/badge/AWS%20provider-~%3E%205.0-FF9900?logo=amazonaws&logoColor=white)

## Progress

| Phase | Scope | Status |
| :--: | :--- | :--: |
| **0** | Remote state: S3 bucket for Terraform state (`bootstrap/`), S3 backend with native locking | ✅ Done |
| **1** | Core backend: DynamoDB, IAM, 2 Lambda functions, log groups, REST API on API Gateway | ✅ Done |
| **2** | Frontend: private S3 bucket + CloudFront (Origin Access Control), site files, generated API URL | ⬜ Next |
| **3** | Monitoring: CloudWatch alarms and dashboard, SNS email alerts | ⬜ Planned |
| **4** | Notification on new recipe: DynamoDB Streams → Lambda → SNS | ⬜ Planned |
| **5** | CI/CD: Jenkins pipeline running `fmt`, `validate`, `plan`, approval, `apply`, smoke test | ⬜ Planned |

## What Terraform creates (Phase 1)

```mermaid
flowchart LR
  Client(["curl / browser"]) --> API["API Gateway REST API<br/>stage: prod"]
  API -- "POST /" --> ADD["Lambda: add-recipe"]
  API -- "GET /" --> GET["Lambda: get-recipe"]
  ADD --> DDB[("DynamoDB table")]
  GET --> DDB
  ADD -.-> LOGS1["CloudWatch log group"]
  GET -.-> LOGS2["CloudWatch log group"]
  ROLE["IAM role<br/>(least privilege)"] -.-> ADD
  ROLE -.-> GET
```

| Resource | Name (with defaults) | Notes |
| :--- | :--- | :--- |
| DynamoDB table | `ritual-roast-serverless-prod-table` | Partition key `id` (string), **on-demand** billing |
| IAM role | `ritual-roast-serverless-prod-lambda-role` | Trusted by `lambda.amazonaws.com` |
| IAM policies | Managed `AWSLambdaBasicExecutionRole` + inline policy | Inline policy allows only `dynamodb:PutItem` and `dynamodb:Scan` on **this table's ARN** |
| Lambda functions | `…-add-recipe`, `…-get-recipe` | Python 3.13, code zipped by Terraform, table name passed as `TABLE_NAME` |
| Log groups | `/aws/lambda/…-add-recipe`, `/aws/lambda/…-get-recipe` | 7-day retention, created **before** the functions so Terraform owns them |
| REST API | `…-api` (edge-optimized) | `GET` and `POST` on `/` with **Lambda proxy** integration, `OPTIONS` with a mock integration for CORS |
| Lambda permissions | one per function | Allow API Gateway to invoke each function |
| Deployment + stage | `prod` | Deployment has a hash-based **redeployment trigger** |

## Folder structure

```text
terraform/
├── README.md
├── versions.tf          # Terraform and provider version constraints (aws, archive)
├── providers.tf         # AWS provider, region, default tags
├── backend.tf           # S3 remote state with native locking
├── variables.tf         # aws_region, project_name, environment
├── locals.tf            # name_prefix = "<project>-<environment>"
├── dynamodb.tf          # recipes table
├── iam.tf               # Lambda execution role and policies
├── lambda.tf            # zip packaging, log groups, 2 Lambda functions
├── api_gateway.tf       # REST API, methods, integrations, CORS, deployment, stage
├── outputs.tf           # api_invoke_url, dynamodb_table_name
├── .terraform.lock.hcl  # pinned provider versions (committed on purpose)
└── bootstrap/           # one-time setup: creates the state bucket (local state)
    ├── main.tf  providers.tf  outputs.tf
```

## Design decisions

| Decision | Why |
| :--- | :--- |
| **Remote state in S3 with `use_lockfile`** | State is shared and versioned. S3 native locking (Terraform ≥ 1.10) removes the need for a separate DynamoDB lock table |
| **Separate `bootstrap/` folder with local state** | The state bucket cannot store the state of the code that creates it; this breaks the chicken-and-egg problem |
| **Bucket hardening** | Versioning, AES-256 encryption and all four public-access blocks enabled on the state bucket |
| **One naming scheme** (`local.name_prefix`) | Every resource name derives from `project_name` and `environment`, so another environment is a variable change |
| **`default_tags` on the provider** | Every resource is tagged with `Project` and `Environment` without repeating tags |
| **Least-privilege IAM** | The console version used `AmazonDynamoDBFullAccess`; here the role can only `PutItem` and `Scan` one table |
| **Resource references instead of typed values** | The IAM policy uses `aws_dynamodb_table.recipes.arn`, the Lambdas get `aws_dynamodb_table.recipes.name`, so dependencies are explicit and ordering is automatic |
| **Lambda code zipped with `archive_file`** | `source_code_hash` makes Terraform redeploy the functions only when the Python files change |
| **Lambda proxy (`AWS_PROXY`) integration** | Fewer resources than the non-proxy setup used in the console version; the Lambda controls status code and headers |
| **Redeployment trigger on the API deployment** | API Gateway does not redeploy on its own; a hash of the methods and integrations forces a new deployment when they change |
| **Commit `.terraform.lock.hcl`** | Everyone (and CI) gets the same provider versions |

### Application changes made for Terraform

| File | Change | Reason |
| :--- | :--- | :--- |
| `backend/AddRecipe.py`, `backend/GetRecipe.py` | Table name read from the `TABLE_NAME` environment variable; hard-coded region removed | The same code works for any environment; Lambda provides the region automatically |
| `backend/GetRecipe.py` | Added `Access-Control-Allow-Origin` to success **and** error responses | With proxy integration, API Gateway no longer adds CORS headers for you |

## How to use it

**Prerequisites:** Terraform ≥ 1.10, AWS CLI configured (`aws sts get-caller-identity` works), permission to create the resources above.

```bash
# 0. One time: create the state bucket (local state)
cd 03-serverless/terraform/bootstrap
terraform init
terraform apply                      # note the bucket name in the output

# 1. Point the backend at YOUR bucket
#    edit backend.tf -> bucket = "<name from the output above>"

# 2. Deploy the stack
cd ..
terraform init
terraform fmt -check && terraform validate
terraform plan
terraform apply

# 3. Test through the API
API=$(terraform output -raw api_invoke_url)
curl -X POST "$API" -H "Content-Type: application/json" \
  -d '{"name":"Tester","email":"test@example.com","recipe_name":"Turkish Coffee","ingredients":"Coffee, water, sugar","description_main":"Rich foamy coffee"}'
curl "$API"

# 4. Remove everything (the bootstrap bucket is kept)
terraform destroy
```

> The state bucket is versioned, so deleting it later means removing all object versions first. Always destroy the main stack **before** the bootstrap bucket.

## Evidence

### Phase 0 — remote state bucket

<table>
  <tr>
    <td width="33%"><img src="../docs/images/terraform/01-bootstrap-apply.png" alt="Bootstrap apply"><br><sub>Bootstrap <code>apply</code>: 5 resources created</sub></td>
    <td width="33%"><img src="../docs/images/terraform/02-state-bucket.png" alt="State bucket"><br><sub>State bucket in <code>eu-west-2</code></sub></td>
    <td width="33%"><img src="../docs/images/terraform/03-state-file-in-bucket.png" alt="State file"><br><sub>Project state stored in S3</sub></td>
  </tr>
</table>

### Phase 1 — core backend

![apply outputs](../docs/images/terraform/04-phase1-apply-outputs.png)

<table>
  <tr>
    <td width="50%"><img src="../docs/images/terraform/05-api-gateway-resources.png" alt="API Gateway"><br><sub>REST API with <code>GET</code>, <code>POST</code> (Lambda) and <code>OPTIONS</code> (mock)</sub></td>
    <td width="50%"><img src="../docs/images/terraform/06-dynamodb-table.png" alt="DynamoDB"><br><sub>On-demand DynamoDB table, partition key <code>id</code></sub></td>
  </tr>
</table>

**Data written through the API** shows up in DynamoDB:

![DynamoDB items](../docs/images/terraform/07-dynamodb-items.png)

**`curl` against the invoke URL** (GET returns the stored recipes):

![curl](../docs/images/terraform/08-curl-get-recipes.png)

**POST and GET from the terminal, and the matching Lambda log events** in CloudWatch:

![curl post and get](../docs/images/terraform/10-curl-post-and-get.png)
![Lambda log events](../docs/images/terraform/11-lambda-log-events.png)

**Log groups created and owned by Terraform:**

![Log groups](../docs/images/terraform/09-cloudwatch-log-groups.png)

## Findings and lessons

- **The API accepts an empty POST.** One of the three items in the table has every field `null` (see the DynamoDB and `curl` output above), which looks like a request sent without a body. `AddRecipe` does not validate its input. Next step: reject missing required fields with a `400` response.
- **The frontend still expects the old response shape.** `frontend/recipe_api.js` does `JSON.parse(data.body)`, which matched the console-built non-proxy API. With the proxy integration used here the response body is the recipe list itself, so this is the first thing to fix in Phase 2.
- **API Gateway needs an explicit redeployment trigger.** Without it, changing a method would update the resource but not the live stage.
- **Terraform ordering is dependency-driven.** Referencing `aws_dynamodb_table.recipes.arn` and the log groups (`depends_on`) removed any need to think about creation order.

## Next

1. **Phase 2:** S3 + CloudFront with Origin Access Control, upload the site, render the API URL into the frontend with `templatefile`, and fix the response parsing.
2. **Phase 3–4:** CloudWatch alarms and dashboard, SNS alerts, and an email on every new recipe via DynamoDB Streams.
3. **Phase 5:** Jenkins pipeline for `plan` / approval / `apply`.

## Possible improvements

- Add input validation to `AddRecipe` and use `datetime.now(timezone.utc)` (`utcnow()` is deprecated).
- Declare the `random` provider explicitly in `bootstrap/providers.tf`, and consider aligning the AWS provider major version between `bootstrap/` (6.x) and the main folder (5.x).
- Split repeated API Gateway blocks into a small module or `for_each` once more routes are added.
- Move the state bucket name into a backend config file or `-backend-config` so `backend.tf` contains no environment-specific values.
