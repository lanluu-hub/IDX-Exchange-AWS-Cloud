# PropertyLite — Disaster Recovery Runbook

**Test date:** December 9, 2026 (UTC)  
**Region:** us-east-1  
**ECS cluster:** training-cluster  
**ECS service:** property-api-service

## Objective

Validate application resilience, automatic ECS task recovery, single-AZ operation, and data integrity during simulated infrastructure failures.

## Recovery Architecture

PropertyLite runs two ECS Fargate tasks distributed across `us-east-1a` and `us-east-1b`. An Application Load Balancer routes traffic to healthy tasks, while DynamoDB provides persistent storage independent of the application containers.

## Exercise 1 — Automatic Task Recovery

1. Confirm two healthy ECS tasks across separate AZs.
2. Record the checksum of property `R100001` and begin continuous HTTP monitoring.
3. Stop the ECS task in `us-east-1b`.
4. Allow ECS to provision a replacement automatically.
5. Verify service stability, task placement, and data integrity.

ECS replaced the failed task in its original AZ while the surviving task continued serving requests. Full capacity was confirmed restored after 151 seconds.

## Exercise 2 — Controlled AZ Evacuation

1. Save the original ECS network configuration.
2. Restrict ECS placement to the private subnet in `us-east-1a`.
3. Monitor application availability throughout the blue/green deployment.
4. Confirm both replacement tasks are running in `us-east-1a`.
5. Restore the original two-subnet network configuration.
6. If ECS does not redistribute tasks automatically, initiate a forced deployment.
7. Verify one running task per AZ, application health, and data integrity.

Both tasks were successfully deployed into the surviving AZ after 523 seconds. Restoring the original network configuration did not immediately redistribute the tasks. A forced deployment successfully restored multi-AZ placement.

## Measured Results

| Metric                              | Task Recovery | AZ Evacuation |
| ----------------------------------- | ------------- | ------------- |
| Capacity recovery / evacuation time | 151 seconds   | 523 seconds   |
| Observed availability               | 100%          | 100%          |
| Failed HTTP requests                | 0             | 0             |
| Observed downtime                   | 0 seconds     | 0 seconds     |
| Sampled data integrity              | Passed        | Passed        |

During the evacuation and restoration monitoring period, all 1,449 HTTP requests returned status code 200.

**RTO assessment:** No application interruption was observed. Full task capacity was confirmed restored within 151 seconds, while controlled AZ evacuation completed within 523 seconds.

**RPO assessment:** No changes were detected in the sampled property record. An actual RPO was not established because the workload is read-only and no concurrent data writes were tested.

## Limitations and Lessons Learned

- Automatic task recovery and controlled single-AZ operation were demonstrated, but automatic failover during a complete AZ outage was not tested.
- The single NAT Gateway remains an AZ-level dependency.
- Restoring subnet configuration alone did not immediately restore balanced task placement. A forced deployment was required.
- Sampled HTTP monitoring cannot exclude brief interruptions between requests.

## Evidence

Supporting availability logs, task placement records, recovery timestamps, and data integrity checksums are available in `week-12/evidence/`.
