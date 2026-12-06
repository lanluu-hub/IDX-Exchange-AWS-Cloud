# Week 11 Runbook: Observability, Well-Architected, and Cost Optimization

**Goal:** make PropertyLite on ECS Fargate observable and cheap to reason about. You will build a CloudWatch dashboard and CPU alarm entirely from the CLI, wire the alarm to email through SNS, prove the alarm fires, find your top cost drivers, and score your architecture against the six Well-Architected pillars.

**Time:** about 2 hrs concepts, 4 to 6 hrs lab, spread over two days (see the 24-hour delay below).
**Cost:** one small Fargate task plus a few cents of CloudWatch. Everything else here is free or a few cents. Tear down at the end.
**Environment:** Windows + WSL2 Ubuntu. Commands run in the WSL terminal.

**Sources:** facts below come from official AWS documentation, listed at the end. Where I'm using general knowledge instead, I say so.

---

## Read this first: where this runbook differs from the handbook

I checked the handbook's Week 11 against current AWS docs. Six things matter.

1. **Start Cost Explorer on Day 1, not on lab day.** AWS says that after you first enable it, the current month's data takes about 24 hours to appear, and the rest takes a few days. The handbook has you open it and read it in the same sitting, which shows an empty screen. Step 1 starts the clock.
2. **Typo in the alarm command.** The handbook's alarm uses `Value=trainingcluster` (a PDF line wrap ate the hyphen). Your cluster is `training-cluster`. A wrong dimension value creates an alarm on a metric that doesn't exist, and it sits in `INSUFFICIENT_DATA` forever.
3. **`dashboard.json` is missing `region`.** The CloudWatch dashboard reference marks `region` as required for metric widgets, and the handbook's file omits it (and the layout fields). The version here includes them.
4. **You can't run `stress` on Fargate.** Week 6's stress test was on EC2 where you could SSH in. Fargate gives you no host access. This runbook tests the alarm two ways: AWS's documented `set-alarm-state` command for the notification path, and a request flood from your laptop for a real CPU spike.
5. **Debug Lab 11.3's root cause is wrong.** The handbook says "No data available" is usually Container Insights being off. AWS's ECS metrics page says ECS sends the `AWS/ECS` metrics (including service-level CPU and memory) at one-minute intervals for resources that have tasks in `RUNNING` state, with no mention of Container Insights as a prerequisite. If the service has no running tasks, no metrics are sent. The corrected diagnosis is in Part D.
6. **Lab 11.2's rightsizing check is EC2-only.** "Low Utilization Amazon EC2 Instances" looks at EC2, and your stack is Fargate. AWS's docs also disagree with each other on which Trusted Advisor checks a basic account gets, so I can't promise you'll see that check. AWS Compute Optimizer does support ECS services on Fargate, so Step 9 uses it instead (with the caveat that it needs 24 hours of metrics).

---

## Part A. Concepts (read before touching anything)

### 1. Monitoring vs observability
- **Metrics:** numbers over time (CPU percent, request count). Cheap, easy to alarm on. Analogy: the speedometer and temperature gauge on a car dashboard.
- **Logs:** a timestamped record of events. Analogy: the flight recorder; you read it after something goes wrong.
- **Traces:** the path of one request across services. You don't need these until you have multiple services.

Week 11 covers metrics, logs, and alarms. A useful rule of thumb from general SRE practice: watch four "golden signals": latency, traffic, errors, and saturation. CPU is a **saturation** signal. It's a decent start, but it doesn't tell you if users get errors. You'll add error and latency alarms in Week 12 once there's an ALB.

### 2. How a CloudWatch metric is identified
Analogy: a spreadsheet. The **namespace** is the workbook, the **metric name** is the column, and the **dimensions** are the row labels that say which resource the number belongs to.

```
Namespace:   AWS/ECS
Metric:      CPUUtilization
Dimensions:  ClusterName = training-cluster
             ServiceName = property-api-service
```
Each unique combination of namespace, metric name, and dimension values is its own separate metric. If you type `trainingcluster` instead of `training-cluster`, CloudWatch happily treats that as a different metric that has never received any data. It won't warn you. This is the single most common cause of "No data" and stuck alarms.

Other vocabulary:
- **Datapoint:** one value at one timestamp.
- **Period:** how many seconds are rolled into one datapoint (a multiple of 60 for these metrics).
- **Statistic:** how you roll them up (Average, Maximum, Sum).

### 3. What ECS actually reports
Per AWS's ECS metrics page: ECS sends metrics to CloudWatch every minute, only for resources that have tasks in the `RUNNING` state. No running task means no metrics.

- `CPUUtilization` and `MemoryUtilization` exist at the **service level** (dimensions `ClusterName, ServiceName`), and service-level metrics are supported on Fargate.
- CPU utilization is the percentage of the CPU **units reserved** that are actually used. Your Week 9 task reserves `cpu = 256` (0.25 vCPU), so 70% means about 0.175 vCPU of real work.

Container Insights is a separate, optional ECS feature that publishes deeper task and container metrics (general knowledge; it adds custom-metric cost). You don't need it for this week's alarm.

### 4. Alarms
Analogy: a smoke detector that waits for two consecutive readings before screaming, so burnt toast doesn't wake the house.

An alarm watches one metric and is always in one of three states:
- **OK:** within threshold.
- **ALARM:** breaching the threshold.
- **INSUFFICIENT_DATA:** not enough data yet (normal for the first few minutes, abnormal if it stays that way).

The handbook's alarm: `period 60`, `evaluation-periods 2`, `threshold 70`, `GreaterThanThreshold`. In plain English: "if the average CPU is above 70% for two consecutive one-minute periods, go to ALARM."

An alarm can run **actions** on a state change, such as publishing to an SNS topic. Important testing detail from AWS's `set-alarm-state` docs: the configured action only runs when the new state differs from the previous one. Setting an alarm to ALARM when it's already in ALARM does nothing.

### 5. SNS (the group chat)
Amazon SNS is publish/subscribe. A **topic** is a channel. **Subscriptions** are the people (an email address, an SMS number) listening to it. The alarm publishes one message to the topic, and SNS fans it out to every subscriber.

Email subscriptions have to be **confirmed**: SNS emails you a link, and until you click it the subscription is in a "PendingConfirmation" state and receives nothing (general knowledge). That's the most common reason "my alarm worked but I got no email."

### 6. Dashboards
A dashboard is a JSON document (`DashboardBody`) with a list of **widgets** laid out on a grid (`x`, `y`, `width`, `height`). A metric widget lists metrics as arrays like `["AWS/ECS","CPUUtilization","ClusterName","training-cluster","ServiceName","property-api-service"]` and needs `region`, `period`, and `stat`. Writing a dashboard as JSON is "monitoring as code": it's reviewable, repeatable, and you can commit it to git.

Pricing note from general knowledge, so verify on the CloudWatch pricing page: a small number of dashboards and alarms fall in the free tier, and extra ones cost a small monthly fee each. Delete yours at teardown.

### 7. Logs
Your Week 9 Terraform created the log group `/ecs/property-api`. A **log group** holds **log streams** (one per task). **Retention** (you set 7 days) controls how long they're kept, and storage is billed, so retention matters for cost. **CloudWatch Logs Insights** lets you query logs with a small query language (an optional stretch below).

### 8. The cost toolbox: which tool answers which question

| Tool | Question it answers | Notes |
|---|---|---|
| **Budgets** (Week 1) | "Tell me when spend crosses a line." | Alerts, not analysis |
| **Cost Explorer** | "Where did the money go?" Group by service, filter by date. | Can't be enabled via API; open it in the console. Data about 24 hours behind on first enable; costs reflect usage up to the previous day. API calls cost $0.01 per paginated request, so use the console. |
| **Cost Anomaly Detection** | "Alert me on unusual spend." | AWS sets it up automatically when you enable Cost Explorer |
| **Compute Optimizer** | "Is this resource the right size?" | Supports ECS services on Fargate; needs opt-in and enough metric history |
| **Trusted Advisor** | "Does my account follow best practices?" | Which checks you get depends on your support plan |

### 9. What drives Fargate cost (general knowledge, check the pricing page)
- Fargate charges for vCPU and memory per unit of time while a task runs, so a task left running all week costs real money.
- **Public IPv4 addresses are billed** (your Week 9 task has one). I'm fairly sure this is true since early 2024, but verify on the VPC pricing page.
- A **NAT Gateway** charges per hour plus per GB. You turned it off in Week 9 on purpose.
- CloudWatch: custom metrics, alarms, dashboards, and log ingestion and storage.

Prediction exercise: before you open Cost Explorer, write down your guess for your top three services. Then compare. That's how you learn what you actually understand.

### 10. The Well-Architected Framework
Six pillars. AWS's definitions page lists them as operational excellence, security, reliability, performance efficiency, cost optimization, and sustainability. In your own words:

| Pillar | What it asks |
|---|---|
| **Operational excellence** | Can you run it, see what it's doing, and keep improving how you run it? |
| **Security** | Is data and access protected, with traceability? |
| **Reliability** | Does it recover from failure on its own, and have you tested that? |
| **Performance efficiency** | Are you using the right resources, and do they keep fitting as demand changes? |
| **Cost optimization** | Are you getting business value at the lowest sensible price, with no waste? |
| **Sustainability** | Are you minimizing the resources and energy the workload consumes? |

Two ideas worth carrying: a review is about finding **risks and next improvements**, not passing or failing; and AWS's docs note that trade-offs exist between pillars (for example you might sacrifice reliability to save cost in a dev environment), but security and operational excellence are generally not traded away. The AWS Well-Architected Tool is available at no cost in the console, and you can use it if you want a guided version of this exercise.

### Self-check (answer out loud before Step 1)
1. What are the three parts that identify a CloudWatch metric, and what happens if one dimension value has a typo?
2. Why would the Week 9 service produce no `AWS/ECS` metrics at all?
3. What do `period 60`, `evaluation-periods 2`, and `threshold 70` mean together?
4. Why doesn't `set-alarm-state ... ALARM` send an email if the alarm is already in ALARM?
5. Why is Cost Explorer useless for the first day you enable it?
6. Name one pillar where you'd accept a trade-off in a training environment, and one you wouldn't.

---

## Part B. Preflight

### 1. Week 9 stack must be running
The metrics only exist while a task is `RUNNING`. Check:
```bash
export AWS_REGION=us-east-1
aws ecs describe-services --cluster training-cluster --services property-api-service \
  --query "services[0].{running:runningCount,desired:desiredCount}" --region $AWS_REGION
```
Expected: `running: 1, desired: 1`. If the cluster is gone, rebuild with the Week 10 runbook's Preflight 1 section (create the ECR repo, push the image, `terraform apply` in `week-09/`).

### 2. Folder
```bash
cd ~/aws-cloud-engineer-journey
mkdir -p week-11
```

### 3. Tools
```bash
sudo apt-get install -y jq
aws --version
```

---

## Part C. The lab

### Step 1 (Day 1). Start the two 24-hour clocks
**1a. Cost Explorer.** Console: Billing and Cost Management, Cost Explorer, **Launch Cost Explorer**. AWS says it can't be enabled via API; opening it in the console is the enable action. Opening it also sets up Cost Anomaly Detection automatically (an AWS services monitor and a daily summary subscription). Don't read any charts yet. Close the tab.

**1b. Compute Optimizer.** From the AWS Compute Optimizer launch blog for Fargate:
```bash
aws compute-optimizer update-enrollment-status --status Active --region $AWS_REGION
```
Per AWS, recommendations for ECS services on Fargate need at least 24 hours of metrics in the past 14 days. Your Week 9 service probably hasn't run that long, so expect "no recommendation" yet. Opting in now lets the data start counting.

**You'll know it worked when:** the Cost Explorer page shows the welcome/"preparing data" state, and the Compute Optimizer command returns JSON with `"status": "Active"`.

**Common mistakes:** coming back an hour later expecting charts. Leave both for tomorrow. If you can't opt in because of permissions, you're probably on a non-admin profile; check `aws sts get-caller-identity`.

---

### Step 2. Confirm the metrics exist before building anything on them
```bash
aws cloudwatch list-metrics --namespace AWS/ECS \
  --dimensions Name=ClusterName,Value=training-cluster Name=ServiceName,Value=property-api-service \
  --region $AWS_REGION --query "Metrics[].MetricName"
```
Expected: a list that includes `CPUUtilization` and `MemoryUtilization`.

**You'll know it worked when:** both names appear. If the list is empty, don't continue. Go to Part D, "No data available."

**Common mistakes:** a task that started less than a few minutes ago (wait 2 to 3 minutes and retry); wrong region; a typo in the cluster or service name.

---

### Step 3. Create the dashboard from JSON
```bash
cd ~/aws-cloud-engineer-journey/week-11
cat > dashboard.json <<'EOF'
{
  "widgets": [
    {
      "type": "metric",
      "x": 0, "y": 0, "width": 12, "height": 6,
      "properties": {
        "metrics": [
          ["AWS/ECS", "CPUUtilization", "ClusterName", "training-cluster", "ServiceName", "property-api-service"]
        ],
        "period": 60,
        "stat": "Average",
        "region": "us-east-1",
        "title": "ECS CPU Utilization (%)",
        "view": "timeSeries"
      }
    },
    {
      "type": "metric",
      "x": 12, "y": 0, "width": 12, "height": 6,
      "properties": {
        "metrics": [
          ["AWS/ECS", "MemoryUtilization", "ClusterName", "training-cluster", "ServiceName", "property-api-service"]
        ],
        "period": 60,
        "stat": "Average",
        "region": "us-east-1",
        "title": "ECS Memory Utilization (%)",
        "view": "timeSeries"
      }
    }
  ]
}
EOF
jq . dashboard.json > /dev/null && echo "JSON is valid"
aws cloudwatch put-dashboard --dashboard-name training-dashboard \
  --dashboard-body file://dashboard.json --region $AWS_REGION
```
The `jq` line catches syntax errors before AWS does. A good response from `put-dashboard` has an empty `DashboardValidationMessages` list.

Open it: Console, CloudWatch, Dashboards, `training-dashboard`.

**You'll know it worked when:** two graphs render with a line (it may be flat and low; Flask is idle).

**Common mistakes:** the PowerShell/WSL copy-paste turning straight quotes into smart quotes (the `jq` check catches this); a dashboard region that doesn't match where the service runs; setting the time range (top right) to a window before the task existed.

---

### Step 4. SNS topic and email subscription
```bash
TOPIC_ARN=$(aws sns create-topic --name training-alerts --query TopicArn --output text --region $AWS_REGION)
echo $TOPIC_ARN

aws sns subscribe --topic-arn $TOPIC_ARN --protocol email \
  --notification-endpoint <your-email> --region $AWS_REGION
```
Now **open your inbox, find the "AWS Notification - Subscription Confirmation" email (check spam), and click Confirm.** Then verify:
```bash
aws sns list-subscriptions-by-topic --topic-arn $TOPIC_ARN --region $AWS_REGION \
  --query "Subscriptions[].SubscriptionArn"
```
**You'll know it worked when:** the output shows a full ARN, not the word `PendingConfirmation`.

**Common mistakes:** skipping the confirmation click; using a work email that filters AWS mail; losing `$TOPIC_ARN` when the terminal closes (re-fetch with `aws sns list-topics`).

---

### Step 5. Create the CPU alarm
```bash
aws cloudwatch put-metric-alarm \
  --alarm-name high-cpu-property-api \
  --alarm-description "PropertyLite CPU above 70% for 2 minutes" \
  --namespace AWS/ECS \
  --metric-name CPUUtilization \
  --dimensions Name=ClusterName,Value=training-cluster Name=ServiceName,Value=property-api-service \
  --statistic Average --period 60 --evaluation-periods 2 --threshold 70 \
  --comparison-operator GreaterThanThreshold \
  --alarm-actions $TOPIC_ARN \
  --ok-actions $TOPIC_ARN \
  --region $AWS_REGION
```
`--ok-actions` is an addition: it also emails you when the alarm recovers, so you can see the full cycle.

Check the state (wait 2 to 3 minutes first):
```bash
aws cloudwatch describe-alarms --alarm-names high-cpu-property-api --region $AWS_REGION \
  --query "MetricAlarms[0].{state:StateValue,reason:StateReason}"
```
**You'll know it worked when:** the state moves from `INSUFFICIENT_DATA` to `OK`.

**Common mistakes:** the `trainingcluster` typo from the handbook (stays `INSUFFICIENT_DATA`); `$TOPIC_ARN` empty (the command may error or create an alarm with no action; re-check with `echo`).

---

### Step 6. Test the notification path (fast, deterministic)
This uses `set-alarm-state`, which AWS documents as temporarily changing an alarm's state for testing. It runs the configured action when the state changes. Set OK first so the alarm is definitely not already in ALARM:
```bash
aws cloudwatch set-alarm-state --alarm-name high-cpu-property-api \
  --state-value OK --state-reason "pre-test reset" --region $AWS_REGION
aws cloudwatch set-alarm-state --alarm-name high-cpu-property-api \
  --state-value ALARM --state-reason "testing the SNS path" --region $AWS_REGION
```
AWS notes that a metric alarm returns to its real state quickly, often within seconds, so the ALARM state mostly shows up in the alarm's **History** tab and in:
```bash
aws cloudwatch describe-alarm-history --alarm-name high-cpu-property-api \
  --history-item-type StateUpdate --max-items 5 --region $AWS_REGION
```
**You'll know it worked when:** an email arrives with the alarm name and your test reason, and the history shows an `OK` to `ALARM` transition.

**Common mistakes:** setting `ALARM` when it's already `ALARM` (no action, no email); unconfirmed subscription; email in spam.

---

### Step 7. Trigger a real CPU alarm
Now prove the *metric to alarm* path works, not just the email path. Get the task IP using your Week 10 helper, then flood the service from your laptop for 5 minutes:
```bash
cd ~/aws-cloud-engineer-journey
IP=$(./week-10/get-task-ip.sh)
curl http://$IP:8080/health

for i in $(seq 1 20); do
  timeout 300 bash -c "while true; do curl -s http://$IP:8080/properties > /dev/null; done" &
done
wait
```
In a second terminal, watch the alarm:
```bash
watch -n 20 "aws cloudwatch describe-alarms --alarm-names high-cpu-property-api --region us-east-1 --query 'MetricAlarms[0].StateValue' --output text"
```
**You'll know it worked when:** the dashboard CPU line climbs above 70, the alarm flips to `ALARM` after about 2 to 3 minutes, you get an email, and a few minutes after the flood ends it returns to `OK` and emails again (because of `--ok-actions`).

**Confidence note:** I haven't run this load test. A 0.25 vCPU Fargate task running Flask's development server should saturate easily, but if CPU stays under 70, raise the loop count (for example 40) or keep the flood going longer. If you still can't get there, the Step 6 test is the required proof; record that in your notes.

**Common mistakes:** running it for less than 2 minutes; the task IP having changed (rerun the helper); ending the terminal mid-flood (the `timeout` stops the loops on its own after 300 seconds).

---

### Step 8 (Day 2). Cost Explorer: find your top three cost drivers
Console: Billing and Cost Management, Cost Explorer. Settings: date range **last 7 days**, granularity **Daily**, **Group by Service**. Per AWS, costs reflect usage up to the previous day, so today's lab resources may not show yet.

Fill in a short table in `week-11/README.md`:

| Rank | Service | Cost | Why it incurred cost |
|---|---|---|---|
| 1 | | | |
| 2 | | | |
| 3 | | | |

Compare against the guess you wrote in Concept 9. For each service, name the specific resource from this program that caused it (for example "Fargate task running since Week 9" or "public IPv4 on the task"). A line item you can't explain is a signal to investigate.

**You'll know it worked when:** you can name the top three services and a specific cause for each, without guessing.

**Common mistakes:** querying a window before your Week 9 resources existed; expecting the lab's own cost to show up the same day; using the CLI (`aws ce get-cost-and-usage`) repeatedly, since each paginated API request costs $0.01.

---

### Step 9. Rightsizing check (the Fargate-appropriate version)
**9a. Compute Optimizer.** Get your service ARN, then ask for recommendations:
```bash
SERVICE_ARN=$(aws ecs describe-services --cluster training-cluster --services property-api-service \
  --query "services[0].serviceArn" --output text --region $AWS_REGION)
aws compute-optimizer get-ecs-service-recommendations --service-arns $SERVICE_ARN --region $AWS_REGION
```
Expect one of two outcomes. If the service has less than 24 hours of metrics in the last 14 days, there will be no recommendation yet. If it has enough, you'll see a finding such as over-provisioned and a suggested CPU/memory size. Either is a valid result; write down which one you got and why.

**9b. Trusted Advisor.** Open it in the console and record which checks you can see. AWS's documentation is inconsistent on exactly which checks a basic account gets (one page says service limits plus a handful of security and fault-tolerance checks; another says every account gets a set of 56). Don't fight it: screenshot what's available and note anything locked.

**You'll know it worked when:** you have a written outcome for both, even if the outcome is "not enough data" or "not available on my plan."

---

### Step 10. The Well-Architected review (deliverable)
Create `week-11/well-architected-review.md`. The handbook says to score your capstone-in-progress. Your capstone isn't built yet, so score **your current stack**: the Week 9 Fargate service, the Week 10 pipeline, and today's monitoring. Use this structure:

```markdown
# Well-Architected Review: PropertyLite (current state, Weeks 5 to 11)

Scale: 1 = serious risk, 3 = acceptable for training, 5 = production-ready.

| Pillar | Score | Evidence (what I can point at) | One gap | One fix |
|---|---|---|---|---|
| Operational excellence | | | | |
| Security | | | | |
| Reliability | | | | |
| Performance efficiency | | | | |
| Cost optimization | | | | |
| Sustainability | | | | |
```
Write one short paragraph below the table on which pillar you'd fix first and why.

**Prompts per pillar** (answer them honestly for your own setup):
- **Operational excellence:** Can someone rebuild this without you (Terraform plus pipeline)? Would you know it broke without checking manually? Do you have a rollback procedure written down?
- **Security:** Who can reach port 8080? Is traffic encrypted? Are there stored credentials anywhere? What can the deploy role do?
- **Reliability:** What happens if the one task dies? If an AZ fails? Where does the data live?
- **Performance efficiency:** What serves requests (Flask's dev server)? How is the data read? Did you ever measure latency?
- **Cost optimization:** What's running right now that doesn't need to be? What did Cost Explorer say?
- **Sustainability:** How much of the reserved CPU and memory is actually used?

**Starting ideas for gaps (verify each against your own setup, they are my guesses, not facts about your account):**
- Operational excellence: the alarm only watches CPU; no alarm on errors or latency; deploys use the mutable `latest` tag.
- Security: port 8080 open to `0.0.0.0/0` over plain HTTP, public IP on the task.
- Reliability: a single task (ECS restarts it, but there's a gap) and no load balancer health checking.
- Performance efficiency: the Flask development server and a CSV re-read on every request.
- Cost optimization: always-on resources and billed public IPv4; no schedule or teardown automation.
- Sustainability: very low CPU utilization on reserved capacity; right-sizing could shrink it.

Write the scores and wording in your own voice; the handbook is explicit that this is meant to be your reasoning.

---

### Step 11 (optional stretch). Query your logs
Console: CloudWatch, Logs Insights, select `/ecs/property-api`, time range last hour:
```
fields @timestamp, @message
| sort @timestamp desc
| limit 20
```
You should see the request lines from your Step 7 flood. To count requests by HTTP status (untested, adjust the pattern to match what you see in your own log lines):
```
parse @message '"* * HTTP/1.1" *' as method, path, status
| stats count() by status
```

### Step 12 (optional stretch). Container Insights
Container Insights is an optional ECS cluster setting that adds task and container level metrics (general knowledge). It costs extra, and I didn't verify the current setting names in Terraform, so check the `aws_ecs_cluster` docs before enabling it. If you try it, compare what new metrics appear against the `AWS/ECS` ones you already have.

---

## Part D. Debug lab: dashboard shows "No data available"

**Symptom:** the CPU widget is empty even though the service is clearly serving traffic.

**Diagnose in this order, evidence first:**
1. **Is a task actually `RUNNING`?** AWS says no running tasks means no metrics. Run the Preflight 1 command.
2. **Does the metric exist under exactly those dimensions?** Run Step 2's `list-metrics` command. If it returns results but your widget is empty, your widget's dimension values differ from the real ones. Compare character by character (`training-cluster`, `property-api-service`).
3. **Region.** Your dashboard `region` must match where the service runs, and the console's region selector (top right) must too.
4. **Time range.** The widget's range may predate the task, or the task is minutes old (metrics lag 1 to 3 minutes).
5. **Query the API directly to separate "no data" from "widget broken":**
   ```bash
   aws cloudwatch get-metric-statistics --namespace AWS/ECS --metric-name CPUUtilization \
     --dimensions Name=ClusterName,Value=training-cluster Name=ServiceName,Value=property-api-service \
     --start-time $(date -u -d '15 minutes ago' +%FT%TZ) --end-time $(date -u +%FT%TZ) \
     --period 60 --statistics Average --region us-east-1
   ```
   If this returns datapoints, the metric is fine and the widget is wrong. If it returns an empty list, the problem is the metric source (steps 1 to 3).
6. **Container Insights** only matters if you're graphing metrics from that feature's own namespace, not the `AWS/ECS` CPU metric used here. The handbook's claim doesn't match AWS's metrics documentation.

**Lesson:** "no data" almost always means the exact metric you named isn't being emitted. Check the identity (namespace, name, dimensions) before blaming the tool.

**Other failures you'll hit:**

| Symptom | Cause | Fix |
|---|---|---|
| Alarm stuck in `INSUFFICIENT_DATA` | Wrong dimension value, or no running task | Re-run `describe-alarms` and compare dimensions with `list-metrics` output; fix and re-run `put-metric-alarm` (same name updates it) |
| No email after the alarm fires | Subscription still `PendingConfirmation`, email in spam, wrong address | `list-subscriptions-by-topic`; resubscribe if needed |
| `set-alarm-state ALARM` sends nothing | Alarm was already in `ALARM` | Set `OK` first, then `ALARM` (Step 6) |
| `put-dashboard` returns validation messages | Invalid JSON or missing fields | `jq . dashboard.json`; confirm `region` is present on each metric widget |
| Flood doesn't raise CPU above 70 | Not enough parallel requests | Raise the loop count or duration (Step 7 note) |
| Cost Explorer empty | First 24 hours after enabling | Wait; revisit tomorrow |
| Compute Optimizer: no recommendation | Under 24 hours of metrics in 14 days, or not opted in | Check enrollment status; note it in your write-up |

---

## Part E. Cleanup (non-negotiable)

```bash
aws cloudwatch delete-alarms --alarm-names high-cpu-property-api --region $AWS_REGION
aws cloudwatch delete-dashboards --dashboard-names training-dashboard --region $AWS_REGION
aws sns delete-topic --topic-arn $TOPIC_ARN --region $AWS_REGION
```
Then tear down the Fargate stack (unless you're going straight into Week 12 today):
```bash
cd ~/aws-cloud-engineer-journey/week-09
terraform destroy
aws ecr delete-repository --repository-name property-api --force --region $AWS_REGION
```
Notes:
- AWS says Cost Explorer can't be disabled once enabled, and it's free to view in the console. Leave it.
- Compute Optimizer opt-in is harmless to leave; opt out in its console settings if you want a clean account.
- The Week 10 pipeline will fail on pushes once the ECS service is gone. Disable the workflow or don't push to `propertylite/` until you rebuild.

Verify and check Billing for $0.00 to $1.00:
```bash
aws cloudwatch describe-alarms --region $AWS_REGION --query "MetricAlarms[].AlarmName"
aws cloudwatch list-dashboards --region $AWS_REGION
aws ecs list-clusters --region $AWS_REGION
```

---

## Part F. Deliverable checklist (`week-11/`)
- [ ] `well-architected-review.md` (Step 10, your own words)
- [ ] `dashboard.json`
- [ ] The exact alarm and SNS commands you ran (put them in the README or an `alarm.sh`)
- [ ] Screenshot: dashboard with live CPU and memory graphs
- [ ] Screenshot: alarm in `OK` state, and the alarm email (from Step 6 or Step 7)
- [ ] `README.md` with your top-three-cost-drivers table (Step 8) and your Step 9 outcomes
- [ ] `billing-screenshot.png` after teardown

```bash
cd ~/aws-cloud-engineer-journey
git add week-11
git status          # confirm no secrets and no stray files
git commit -m "week 11: CloudWatch dashboard and alarm, cost review, Well-Architected review"
git push
```
This touches only `week-11/`, so your Week 10 `paths:` filter won't trigger a deploy.

---

## TLDR
Day 1: launch Cost Explorer and opt in to Compute Optimizer (both need about 24 hours). Verify the `AWS/ECS` metrics exist, push `dashboard.json` with `region` included, create an SNS topic and confirm your email, create the CPU alarm with the correct `training-cluster` name, test the email path with `set-alarm-state` (OK first, then ALARM), then flood the service from your laptop to prove a real alarm. Day 2: read Cost Explorer grouped by service, check Compute Optimizer and Trusted Advisor, write the six-pillar review about your current stack, then tear everything down. The three things most likely to break: the `trainingcluster` typo, an unconfirmed SNS subscription, and reading Cost Explorer too soon.

## Next step
Before Week 12, add two more alarms to this setup: one for service memory (`MemoryUtilization`) and one for a "running task count" or "task stopped" signal using what you learned this week. Then ask yourself which of the four golden signals (latency, traffic, errors, saturation) you still can't see. That gap list is your starting point for the capstone's observability work.

---

## Sources (official AWS docs I used)
- Amazon ECS CloudWatch metrics (one-minute interval, `RUNNING` tasks only, `ClusterName`/`ServiceName` dimensions, service-level metrics on Fargate): https://docs.aws.amazon.com/AmazonECS/latest/developerguide/available-metrics.html
- CloudWatch Dashboard Body Structure and Syntax (metric widget fields, `region` required): https://docs.aws.amazon.com/AmazonCloudWatch/latest/APIReference/CloudWatch-Dashboard-Body-Structure.html
- AWS CLI `cloudwatch set-alarm-state` (testing alarms; action runs when state changes): https://docs.aws.amazon.com/cli/latest/reference/cloudwatch/set-alarm-state.html
- CloudWatch API SetAlarmState (SNS message on temporary ALARM; metric alarms revert quickly): https://docs.aws.amazon.com/AmazonCloudWatch/latest/APIReference/API_SetAlarmState.html
- Enabling Cost Explorer (console-only enable, about 24 hours for current-month data, Cost Anomaly Detection set up automatically): https://docs.aws.amazon.com/cost-management/latest/userguide/ce-enable.html
- Analyzing costs with Cost Explorer (cannot be disabled; API pagination charge): https://docs.aws.amazon.com/console/billing/costexplorer
- Billing and Cost Management Home FAQs (first visit opt-in, up to 24 hours): https://aws.amazon.com/aws-cost-management/billing-and-cost-management-console-home/faqs
- AWS Compute Optimizer support for ECS services on Fargate (opt-in command, 24 hours of metrics in 14 days): https://aws.amazon.com/blogs/aws-cloud-financial-management/aws-compute-optimizer-launches-support-for-amazon-ecs-services-on-aws-fargate
- Compute Optimizer resource requirements: https://docs.aws.amazon.com/compute-optimizer/latest/ug/requirements
- Trusted Advisor check reference (checks by support plan): https://docs.aws.amazon.com/awssupport/latest/user/trusted-advisor-check-reference.html
- AWS Well-Architected Framework, Definitions (six pillars, trade-offs): https://docs.aws.amazon.com/wellarchitected/latest/framework/definitions.html
- AWS Well-Architected Framework, Cloud Workloads: https://docs.aws.amazon.com/wellarchitected/latest/framework/workloads.html
- AWS Partner Network Blog, The 6 Pillars of the AWS Well-Architected Framework (design principles): https://aws.amazon.com/blogs/apn/the-6-pillars-of-the-aws-well-architected-framework/
