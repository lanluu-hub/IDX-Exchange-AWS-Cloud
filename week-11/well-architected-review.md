# Well-Architected Review: PropertyLite (current state, Weeks 5 to 11)

**Scope:** an ECS Fargate service in a public-subnet VPC (Terraform), a GitHub Actions deploy pipeline using OIDC, and a CloudWatch dashboard and CPU alarm.
**Scale:** 1 = serious risk, 3 = acceptable for training, 5 = production-ready.

| Pillar                 | Score | One gap                                        | One fix                                                                                              |
| ---------------------- | ----- | ---------------------------------------------- | ---------------------------------------------------------------------------------------------------- |
| Operational excellence | 3     | Alarm only watches CPU; no written rollback    | Add 5xx and latency alarms once the ALB exists; tag images with the commit SHA and document rollback |
| Security               | 2     | Plain HTTP open to the internet on a public IP | ALB with HTTPS, tasks in private subnets, security group open only to the ALB                        |
| Reliability            | 2     | One task and no load balancer health checks    | Two tasks across two AZs behind an ALB, circuit breaker, a real data store                           |
| Performance efficiency | 2     | Flask dev server, CSV re-read on every request | gunicorn, a real data store, right-size from load test numbers                                       |
| Cost optimization      | 3     | Always-on resources; teardown is manual        | Script teardown or set desired count to 0, add a forecast budget alert                               |
| Sustainability         | 3     | Reserved capacity mostly idle                  | Right-size with Compute Optimizer, scale to zero when idle                                           |

---

## Operational excellence (3)

**Evidence:** infrastructure is defined in Terraform (`week-09/main.tf`). A push to `main` builds and deploys through GitHub Actions. The dashboard and alarm are defined as code (`week-11/dashboard.json`).

**Gap:** the only alarm is CPU. A crash loop, a failed deploy, or errors returned to users would not alert me. I also have no written rollback procedure.

**Fix:** once an ALB exists (Week 12), add alarms on 5xx errors and latency. Tag every image with the commit SHA and document rollback as "redeploy the previous SHA."

## Security (2)

**Evidence:** root has MFA and I work as an IAM admin user. The pipeline uses an OIDC role whose trust policy is pinned to this repo's `main` branch, so no AWS keys are stored in GitHub. The deploy role is scoped to one ECR repo and one ECS service. The security group opens only port 8080.

**Gap:** the service is reachable over plain HTTP from `0.0.0.0/0` on a public IP. Anyone can hit it, and nothing is encrypted in transit.

**Fix:** put an ALB with an HTTPS listener in front, move the tasks to private subnets, and allow port 8080 only from the ALB's security group. (A certificate needs a domain I control.)

## Reliability (2)

**Evidence:** ECS replaces a task that stops. During my forced redeploy I saw `running: 2, desired: 1`, which showed ECS starts the new task before stopping the old one. The subnets span two AZs.

**Gap:** the desired count is 1 and nothing health-checks the app from the outside. If the task dies or its AZ fails, the service is down until ECS starts a replacement. The data also lives in a CSV baked into the image, so there is nothing to back up or restore.

**Fix:** run 2 tasks across both AZs behind an ALB with a `/health` check, turn on the ECS deployment circuit breaker, and move the data to RDS or DynamoDB as the capstone requires.

## Performance efficiency (2)

**Evidence:** the task is deliberately small (256 CPU units, 512 MB). I can see CPU and memory on the dashboard, and my request flood showed how it behaves under load.

**Gap:** the app runs on Flask's development server and re-reads and parses the CSV on every request. That's fine for a demo but won't scale.

**Fix:** serve with a production WSGI server such as gunicorn, read from a real data store, and use the load test numbers plus Compute Optimizer to right-size CPU and memory.

## Cost optimization (3)

**Evidence:** I have a zero-spend budget, I reviewed spend in Cost Explorer grouped by service, I left the NAT Gateway off in Week 9, and I destroy the stack after each lab. Log retention is 7 days.

**Gap:** the Fargate task and its public IPv4 address cost money for as long as they run, and nothing automates shutdown. I rely on remembering to tear down.

**Fix:** script the teardown or set the desired count to 0 outside lab hours, add a forecast-based budget alert, and use a single NAT Gateway in the capstone to keep the fixed cost down.

## Sustainability (3)

**Evidence:** the environment is ephemeral and is destroyed after each lab. The task is already small, and utilization is visible on the dashboard.

**Gap:** the reserved CPU and memory are mostly idle, because the service handles almost no traffic.

**Fix:** right-size using Compute Optimizer's recommendation once it has enough data, and scale to zero when idle. Later I could look at ARM64 Fargate tasks, which I'd need to verify support for first.
