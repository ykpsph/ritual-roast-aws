# Terraform — Serverless Infrastructure as Code

[← Back to the Project 3 README](../README.md)

This folder defines the [serverless architecture](../README.md) **entirely in Terraform**: remote state, database, IAM, Lambda, API Gateway, and a CloudFront-delivered static frontend. `terraform apply` builds the whole stack and `terraform destroy` removes it.

![Terraform](https://img.shields.io/badge/Terraform-%E2%89%A5%201.10-7B42BC?logo=terraform&logoColor=white)
![AWS provider](https://img.shields.io/badge/AWS%20provider-~%3E%205.0-FF9900?logo=amazonaws&logoColor=white)

## Progress

| Phase | Scope | Status |
| :--: | :--- | :--: |
| **0** | Remote state: S3 bucket for Terraform state (`bootstrap/`), S3 backend with native locking | ✅ Done |
| **1** | Core backend: DynamoDB, IAM, 2 Lambda functions, log groups, REST API on API Gateway | ✅ Done |
| **2** | Frontend: private S3 bucket, CloudFront with Origin Access Control, site upload, API URL injected at deploy time | ✅ Done |
| **3** | Monitoring: CloudWatch alarms and dashboard, SNS email alerts | ⬜ Planned |
| **4** | Notification on new recipe: DynamoDB Streams → Lambda → SNS | ⬜ Planned |
| **5** | CI/CD: Jenkins pipeline running `fmt`, `validate`, `plan`, approval, `apply`, smoke test | ⬜ Planned |

## Architecture deployed by Terraform

```mermaid
flowchart LR
  User(["Browser"]) --> CF["CloudFront<br/>OAC · HTTPS redirect"]
  CF --> S3[("Private S3 bucket<br/>static site")]
  User -- "REST calls" --> API["API Gateway<br/>stage: prod"]
  API -- "POST /" --> ADD["Lambda: add-recipe"]
  API -- "GET /" --> GET["Lambda: get-recipe"]
  ADD --> DDB[("DynamoDB table")]
  GET --> DDB
  ROLE["IAM role<br/>least privilege"] -.-> ADD
  ROLE -.-> GET
```

## Resources

| Layer | Resource | Notes |
| :--- | :--- | :--- |
| **State** | S3 bucket (`bootstrap/`) | Versioning, AES-256 encryption, all public access blocked |
| **Data** | DynamoDB table `ritual-roast-serverless-prod-table` | Partition key `id` (string), **on-demand** billing |
| **Identity** | IAM role `…-lambda-role` | Trusted by `lambda.amazonaws.com`; managed `AWSLambdaBasicExecutionRole` plus an inline policy allowing only `dynamodb:PutItem` and `dynamodb:Scan` on **this table's ARN** |
| **Compute** | Lambda `…-add-recipe`, `…-get-recipe` | Python 3.13, code zipped by Terraform, table name passed as `TABLE_NAME` |
| **Logging** | CloudWatch log groups `/aws/lambda/…` | 7-day retention, created before the functions so Terraform owns them |
| **API** | REST API (edge-optimized), stage `prod` | `GET` and `POST` on `/` with Lambda proxy integration, `OPTIONS` mock for CORS, one Lambda permission per function, hash-based redeployment trigger |
| **Frontend storage** | S3 bucket `…-frontend-<random>` | Private: all four public-access blocks enabled, `force_destroy` for clean teardown |
| **CDN** | CloudFront distribution + Origin Access Control | SigV4-signed origin requests, HTTP → HTTPS redirect, `GET`/`HEAD` only, default root object `index.html`, IPv6 enabled |
| **Access policy** | S3 bucket policy | Allows `s3:GetObject` **only** for the CloudFront service principal, conditioned on this distribution's ARN |
| **Site content** | `aws_s3_object` uploads | Every file under `frontend/` uploaded with the correct MIME type; `recipe_api.js` rendered from a template with the live API URL |

**Outputs:** `api_invoke_url`, `cloudfront_domain_name`, `dynamodb_table_name`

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
├── frontend.tf          # private S3 bucket, CloudFront + OAC, bucket policy, site upload
├── outputs.tf           # api_invoke_url, cloudfront_domain_name, dynamodb_table_name
├── .terraform.lock.hcl  # pinned provider versions (committed on purpose)
└── bootstrap/           # one-time setup: creates the state bucket (local state)
    ├── main.tf  providers.tf  outputs.tf
```

## Design decisions

| Decision | Rationale |
| :--- | :--- |
| **Remote state in S3 with `use_lockfile`** | Shared, versioned state; S3 native locking (Terraform ≥ 1.10) replaces a separate DynamoDB lock table |
| **Separate `bootstrap/` folder with local state** | The state bucket cannot hold the state of the code that creates it |
| **Single naming scheme** (`local.name_prefix`) | Every name derives from `project_name` and `environment`, so a new environment is a variable change |
| **`default_tags` on the provider** | `Project` and `Environment` tags on every resource without repetition |
| **Least-privilege IAM** | The role can perform two actions on one table instead of using a full-access managed policy |
| **Resource references, not typed values** | ARNs, names and URLs flow between resources, so dependencies and creation order are automatic |
| **`archive_file` + `source_code_hash`** | Lambda functions redeploy only when the Python code changes |
| **Lambda proxy (`AWS_PROXY`) integration** | Fewer resources than a non-proxy setup; the function controls status code, headers and body |
| **Redeployment trigger on the API deployment** | API Gateway does not redeploy by itself; hashing the methods and integrations publishes changes to the `prod` stage |
| **Private bucket + Origin Access Control** | The bucket is never public; only this CloudFront distribution can read it |
| **`for_each` over `fileset` for site files** | New files in `frontend/` are uploaded automatically; `etag` triggers re-upload when content changes |
| **`templatefile` for `recipe_api.js`** | The API invoke URL is injected at deploy time, so the frontend never contains a hand-edited endpoint |
| **Commit `.terraform.lock.hcl`** | Identical provider versions on every machine and in CI |

### Application changes made for Terraform

| File | Change | Reason |
| :--- | :--- | :--- |
| `backend/AddRecipe.py`, `backend/GetRecipe.py` | Table name read from the `TABLE_NAME` environment variable; hard-coded region removed | The same code runs in any environment; Lambda supplies the region |
| `backend/GetRecipe.py` | `Access-Control-Allow-Origin` header on success and error responses | With proxy integration, CORS headers come from the function |
| `frontend/recipe_api.js` | Now a **Terraform template**: `${api_url}` is replaced at deploy time, and JavaScript template literals are escaped as `$${…}`; the gallery reads the response array directly | Matches the proxy integration's response and removes manual endpoint editing |

## Usage

**Prerequisites:** Terraform ≥ 1.10, AWS CLI configured (`aws sts get-caller-identity` succeeds), permissions to create the resources above.

```bash
# 0. One time: create the state bucket (local state)
cd 03-serverless/terraform/bootstrap
terraform init
terraform apply                      # note the bucket name in the output

# 1. Point the backend at that bucket
#    edit ../backend.tf -> bucket = "<name from the output above>"

# 2. Deploy the stack
cd ..
terraform init
terraform fmt -check && terraform validate
terraform plan
terraform apply

# 3. Use it
terraform output cloudfront_domain_name     # open this URL in a browser
API=$(terraform output -raw api_invoke_url)
curl "$API"                                  # list recipes

# 4. Tear down (the bootstrap bucket is kept)
terraform destroy
```

Changes to files under `frontend/` are deployed with `terraform apply`. CloudFront may serve cached copies of a changed file until its cache expires.

> The state bucket is versioned, so deleting it later requires removing all object versions. Destroy the main stack **before** the bootstrap bucket.

## Evidence

### Phase 0 — Remote state

<table>
  <tr>
    <td width="33%"><img src="../docs/images/terraform/01-bootstrap-apply.png" alt="Bootstrap apply"><br><sub>Bootstrap <code>apply</code>: 5 resources created</sub></td>
    <td width="33%"><img src="../docs/images/terraform/02-state-bucket.png" alt="State bucket"><br><sub>State bucket in <code>eu-west-2</code></sub></td>
    <td width="33%"><img src="../docs/images/terraform/03-state-file-in-bucket.png" alt="State file"><br><sub>Project state stored in S3</sub></td>
  </tr>
</table>

### Phase 1 — Core backend

![apply outputs](../docs/images/terraform/04-phase1-apply-outputs.png)

<table>
  <tr>
    <td width="50%"><img src="../docs/images/terraform/05-api-gateway-resources.png" alt="API Gateway"><br><sub>REST API: <code>GET</code> and <code>POST</code> (Lambda), <code>OPTIONS</code> (mock)</sub></td>
    <td width="50%"><img src="../docs/images/terraform/06-dynamodb-table.png" alt="DynamoDB"><br><sub>On-demand DynamoDB table, partition key <code>id</code></sub></td>
  </tr>
</table>

Requests to the invoke URL and the matching Lambda log events:

![curl post and get](../docs/images/terraform/10-curl-post-and-get.png)
![Lambda log events](../docs/images/terraform/11-lambda-log-events.png)

<table>
  <tr>
    <td width="50%"><img src="../docs/images/terraform/07-dynamodb-items.png" alt="DynamoDB items"><br><sub>Items written through the API</sub></td>
    <td width="50%"><img src="../docs/images/terraform/09-cloudwatch-log-groups.png" alt="Log groups"><br><sub>Log groups owned by Terraform</sub></td>
  </tr>
</table>

### Phase 2 — Frontend on S3 + CloudFront

<table>
  <tr>
    <td width="50%"><img src="../docs/images/terraform/12-frontend-bucket.png" alt="Frontend bucket"><br><sub>Private frontend bucket next to the state bucket</sub></td>
    <td width="50%"><img src="../docs/images/terraform/13-frontend-files-in-bucket.png" alt="Files in bucket"><br><sub>Site files uploaded by Terraform</sub></td>
  </tr>
  <tr>
    <td><img src="../docs/images/terraform/14-recipe-submitted-via-cloudfront.png" alt="Recipe submitted"><br><sub>Recipe submitted from the CloudFront URL</sub></td>
    <td><img src="../docs/images/terraform/15-gallery-via-cloudfront.png" alt="Gallery"><br><sub>Gallery rendered from the API response</sub></td>
  </tr>
</table>

End-to-end: the submission arrives in DynamoDB.

![DynamoDB after CloudFront test](../docs/images/terraform/16-dynamodb-items-after-cloudfront.png)
