# Project 3 — Fully Serverless Architecture

> **Stage 3 of 3** · The application re-architected with cloud-native services: a static site on **S3 + CloudFront**, an API on **API Gateway + Lambda**, and a **DynamoDB** table. No VPC, no servers, no containers, nothing to patch or monitor — and you pay only for what is used.

[← Main README](../README.md) · [← Project 2](../02-containerized-ecs-fargate/README.md)

![AWS](https://img.shields.io/badge/AWS-S3%20%7C%20CloudFront%20%7C%20API%20Gateway%20%7C%20Lambda%20%7C%20DynamoDB-FF9900?logo=amazonaws&logoColor=white)
![Python](https://img.shields.io/badge/Lambda-Python%203.13-3776AB?logo=python&logoColor=white)
![JavaScript](https://img.shields.io/badge/Frontend-HTML%20%7C%20CSS%20%7C%20JS-F7DF1E?logo=javascript&logoColor=black)
![Terraform](https://img.shields.io/badge/IaC-Terraform-7B42BC?logo=terraform&logoColor=white)

---

## 1. Why re-architect?

AWS describes seven common migration strategies, the **7 Rs**:

| Strategy | Meaning |
| :--- | :--- |
| Retire | Turn off what you no longer need |
| Retain | Keep as is, revisit later |
| Rehost | "Lift and shift" |
| Relocate | Move whole environments as they are |
| Repurchase | Move to a different product (e.g. SaaS) |
| Replatform | "Lift, tinker and shift" |
| **Refactor / Re-architect** | **Re-imagine the application with cloud-native services** |

Project 1 was essentially a *rehost* of a traditional design; Project 2 was a *replatform* to containers. **Project 3 is a full refactor.**

The business drivers for this iteration:

- The frontend is now plain **HTML, CSS and JavaScript** — no server-side rendering needed.
- No appetite for container orchestration or relational database management.
- No need to run or monitor a VPC network (and its flow logs).
- Lower latency for visitors → caching and global distribution.
- "Make it cheaper" → pay-per-use pricing.
- "We don't want to monitor anything" → fully managed services.

### Requirements → AWS services

| Requirement | Solution |
| :--- | :--- |
| Frontend is a static website | **Amazon S3** |
| Backend logic (Python) without a VPC | **AWS Lambda** — `AddRecipe` and `GetRecipe` functions |
| Alternative to RDS | **Amazon DynamoDB** |
| Route incoming requests to backend logic | **Amazon API Gateway** (REST API) |
| Low latency, caching, global distribution | **Amazon CloudFront** |
| Reduce cost | Pay-per-request services + **AWS Cost Explorer** to track it |

---

## 2. Architecture

### Customer flow

<table>
  <tr>
    <td width="50%"><img src="docs/images/architecture/customer-flow.png" alt="Customer flow"></td>
    <td width="50%" valign="top">

1. The user opens the site through the **CloudFront** distribution (served from the nearest edge location).
2. CloudFront fetches the static files (HTML, JS, images) from the **S3** bucket.
3. The page's JavaScript calls **API Gateway**, which accepts `GET` and `POST` requests and invokes the matching Lambda function.
4. **Lambda** `AddRecipe` writes a recipe to DynamoDB; `GetRecipe` reads the recipes back.
5. **DynamoDB** stores the data — a managed NoSQL database with on-demand capacity.

    </td>
  </tr>
</table>

### High-level design

![High-level design](docs/images/architecture/hld.png)

```text
                     static files                     REST calls
Browser ─▶ CloudFront ───────────▶ S3 bucket
   │
   └──────────────▶ API Gateway ─┬─ POST ─▶ Lambda AddRecipe ─┐
                                 └─ GET  ─▶ Lambda GetRecipe ─┴─▶ DynamoDB (recipes)
                                            (logs → CloudWatch)
```

---

## 3. Low-level design — configuration summary

<details>
<summary><b>DynamoDB · IAM · Lambda</b></summary>

![DynamoDB](docs/images/config-tables/dynamodb.png)
![IAM](docs/images/config-tables/iam.png)
![Lambda](docs/images/config-tables/lambda.png)

</details>

<details>
<summary><b>API Gateway · S3 · CloudFront</b></summary>

![API Gateway](docs/images/config-tables/api-gateway.png)
![S3](docs/images/config-tables/s3.png)
![CloudFront](docs/images/config-tables/cloudfront.png)

</details>

---

## 4. Implementation walkthrough

Resources were built **bottom-up** (data → logic → API → frontend → CDN) so each layer could reference the one below it.

### Step 1 — IAM role for Lambda

| Setting | Value |
| :--- | :--- |
| Role name | `ritual-roast-lambda-dynamodb-access` |
| Policies | `AWSLambdaBasicExecutionRole` (CloudWatch Logs) and `AmazonDynamoDBFullAccess` |

![IAM role](docs/images/console/01-iam-role.png)

### Step 2 — DynamoDB table

| Setting | Value |
| :--- | :--- |
| Table name | `recipes` |
| Partition key | `id` (String) |
| Capacity mode | **On-demand** (pay per request, no capacity planning) |

![DynamoDB table](docs/images/console/02-dynamodb-table.png)

### Step 3 — Lambda functions

Two small Python 3.13 functions (x86_64) sharing the role above — source in [`backend/`](backend):

| Function | Source | What it does |
| :--- | :--- | :--- |
| `AddRecipe` | [`backend/AddRecipe.py`](backend/AddRecipe.py) | Parses the request body, generates a UUID, stores `name`, `email`, `recipe_name`, `description_main`, `ingredients` and a UTC `created_at` timestamp, returns `200` with the new `recipe_id` |
| `GetRecipe` | [`backend/GetRecipe.py`](backend/GetRecipe.py) | Scans the table and returns each recipe's name, title, ingredients and description. The email address is deliberately **not** returned |

![Lambda functions](docs/images/console/03-lambda-functions.png)

### Step 4 — API Gateway

| Setting | Value |
| :--- | :--- |
| API | REST API `RecipeRestAPI` (edge-optimized, IPv4) |
| Methods on `/` | `POST` → Lambda `AddRecipe` · `GET` → Lambda `GetRecipe` · `OPTIONS` → mock integration (CORS pre-flight) |
| CORS | Enabled, with `GET, OPTIONS, POST` allowed and gateway 4xx responses included |
| Stage | `prod` |

![API Gateway resources](docs/images/console/04-api-gateway-resources.png)

### Step 5 — S3 bucket for the frontend

The static site ([`frontend/`](frontend): `index.html`, `recipe_api.js`, `images/`) is uploaded to a general-purpose bucket, `ritual-roast-serverless-bucket`.

![S3 bucket](docs/images/console/05-s3-bucket.png)

> `frontend/recipe_api.js` is a Terraform template: it contains an `${api_url}` placeholder that Terraform replaces with the API invoke URL at deploy time ([section 7](#7-infrastructure-as-code-with-terraform)). When deploying by hand, replace the placeholder with your invoke URL, change `$${` back to `${`, and use a Lambda proxy integration.

### Step 6 — CloudFront distribution

| Setting | Value |
| :--- | :--- |
| Origin | The S3 bucket |
| Origin access | **Origin Access Control (OAC)** — the bucket stays private and is reachable only through CloudFront |
| AWS WAF | Enabled |
| HTTP versions | HTTP/2 (and HTTP/1.1, HTTP/1.0) |
| Price class | Use all edge locations (best performance) |

![CloudFront distribution](docs/images/console/06-cloudfront-distribution.png)

---

## 5. Result

<table>
  <tr>
    <td width="33%"><img src="docs/images/results/01-home.png" alt="Home"><br><sub>Home page delivered by CloudFront</sub></td>
    <td width="33%"><img src="docs/images/results/02-countdown-and-form.png" alt="Countdown and form"><br><sub>Countdown and submission form</sub></td>
    <td width="33%"><img src="docs/images/results/03-recipe-gallery.png" alt="Gallery"><br><sub>Recipes read from DynamoDB via API Gateway + Lambda</sub></td>
  </tr>
</table>

---

## 6. Compared with Project 2

| Concern | Project 2 (Fargate) | **Project 3 (Serverless)** |
| :--- | :--- | :--- |
| Networking | VPC, 12 subnets, NAT Gateway, security groups | **None to manage** |
| Compute | Always-on containers (2 + 2 tasks) | **Runs only when invoked** |
| Database | RDS MySQL + secret rotation | **DynamoDB**, no credentials to rotate (access via IAM role) |
| Frontend | Next.js server | **Static files** on S3 + CDN |
| Latency | Single region | **Edge caching** with CloudFront |
| Scaling | Configure service scaling | **Automatic, per request** |
| Cost model | Pay for running capacity (tasks, NAT, DB) | **Pay per request** |

---

## 7. Infrastructure as Code with Terraform

After building this stack by hand in the console (sections 4–5), I **rebuilt it from scratch in Terraform**, writing every file myself. The code lives in [`terraform/`](terraform) and is built in phases so each one can be applied, tested and destroyed on its own.

| Phase | Scope | Status |
| :--: | :--- | :--: |
| 0 | S3 remote state bucket (`bootstrap/`) and S3 backend with native locking | ✅ Done |
| 1 | DynamoDB, least-privilege IAM, 2 Lambda functions, log groups, REST API | ✅ Done |
| 2 | Private S3 + CloudFront (OAC) frontend, API URL injected at deploy time | ✅ Done |
| 3 | 7 CloudWatch alarms, dashboard, SNS email alerts | ✅ Done |
| 4 | New-recipe notifications (DynamoDB Streams → Lambda → SNS) | ✅ Done |
| 5 | Jenkins pipeline (`plan` → approval → `apply`) | ⬜ Planned |

<table>
  <tr>
    <td width="50%"><img src="docs/images/terraform/04-phase1-apply-outputs.png" alt="terraform apply"><br><sub><code>terraform apply</code> output with the API invoke URL</sub></td>
    <td width="50%"><img src="docs/images/terraform/07-dynamodb-items.png" alt="DynamoDB items"><br><sub>Data written through the Terraform-built API</sub></td>
  </tr>
  <tr>
    <td><img src="docs/images/terraform/13-frontend-files-in-bucket.png" alt="Frontend files"><br><sub>Site files uploaded to the private bucket by Terraform</sub></td>
    <td><img src="docs/images/terraform/15-gallery-via-cloudfront.png" alt="Gallery via CloudFront"><br><sub>Application served through CloudFront</sub></td>
  </tr>
  <tr>
    <td><img src="docs/images/terraform/19-cloudwatch-alarms-list.png" alt="CloudWatch alarms"><br><sub>CloudWatch alarms with SNS actions</sub></td>
    <td><img src="docs/images/terraform/23-new-recipe-email.png" alt="New recipe email"><br><sub>Email sent for each new recipe</sub></td>
  </tr>
</table>

Highlights: the IAM role is scoped to **one table and two actions** (the console version used a full-access managed policy); the API uses a Lambda **proxy integration** with a CORS `OPTIONS` mock and a **redeployment trigger**; the frontend sits in a **private S3 bucket** that only the CloudFront distribution can read (Origin Access Control); the API URL is **injected into the site at deploy time** with `templatefile`; **seven CloudWatch alarms** and a dashboard report to an SNS alerts topic (including recovery notices); and every new recipe triggers an **event-driven email** through DynamoDB Streams, a dedicated Lambda with its own least-privilege role, and SNS. Full details, design decisions and usage instructions are in the [**Terraform README**](terraform/README.md).

---

## 8. Folder structure

```text
03-serverless/
├── README.md
├── frontend/
│   ├── index.html          # static site (HTML + CSS + JS)
│   ├── recipe_api.js       # calls API Gateway (Terraform template: ${api_url} injected at deploy time)
│   └── images/
├── backend/
│   ├── AddRecipe.py        # Lambda: POST → DynamoDB   (table name from TABLE_NAME)
│   ├── GetRecipe.py        # Lambda: GET  ← DynamoDB   (table name from TABLE_NAME)
│   └── NotifyRecipe.py     # Lambda: DynamoDB stream → SNS (new-recipe email)
├── terraform/              # Infrastructure as Code (see terraform/README.md)
│   ├── bootstrap/          # one-time remote-state bucket
│   └── *.tf                # dynamodb, iam, lambda, api_gateway, frontend, monitoring, outputs, ...
└── docs/images/            # architecture, config tables, console shots, Terraform evidence, results
```

## 9. Clean-up

- **Console-built version:** delete in reverse order of creation: CloudFront distribution (disable first) → S3 bucket → API Gateway → Lambda functions → DynamoDB table → IAM role.
- **Terraform-built version:** run `terraform destroy` in [`terraform/`](terraform). Keep the bootstrap state bucket until the main stack is destroyed.
