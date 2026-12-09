# Blue/Green Deployment Runbook

## Objective

Deploy new PropertyLite application revisions without replacing the existing production revision before health validation.

## Configuration

- ECS cluster: `training-cluster`
- ECS service: `property-api-service`
- Deployment strategy: Native ECS `BLUE_GREEN`
- Desired task count: 2
- Target groups: Blue and green
- Health check: `/health`
- Bake time: 5 minutes
- Deployment trigger: GitHub Actions on push to `main`
- Automatic rollback: ECS deployment circuit breaker

## Deployment Sequence

1. Application changes are merged into `main`.
2. GitHub Actions builds and publishes an immutable container image to ECR.
3. A new ECS task definition revision is registered.
4. ECS starts replacement tasks in the inactive target group.
5. ECS validates the replacement revision through deployment health checks.
6. Production traffic shifts to the replacement target group.
7. Both revisions remain available during the five-minute bake period.
8. ECS terminates the previous revision after successful deployment.

## Deployment Results

| Measurement                      | Result                        |
| -------------------------------- | ----------------------------- |
| Previous application version     | 1.2                           |
| New application version          | 1.3                           |
| GitHub Actions result            | Successful                    |
| ECS deployment status            | SUCCESSFUL                    |
| Previous target group            | propertylite-production-blue  |
| New target group                 | propertylite-production-green |
| Deployment duration              | 7m13s                         |
| Application health after cutover | OK, 1.3                       |

## Rollback Procedure

### Automatic Rollback

The ECS deployment circuit breaker is configured to roll back failed deployments to the previous successful revision.

### Manual Rollback During Deployment

Identify the ongoing deployment:

```bash
aws ecs list-service-deployments \
  --cluster training-cluster \
  --service property-api-service
```

Request rollback using the ongoing deployment ARN:

```bash
aws ecs stop-service-deployment \
  --service-deployment-arn "$DEPLOYMENT_ARN" \
  --stop-type ROLLBACK
```

Verify that the previous revision is serving traffic and that ECS reports a successful rollback.

### Rollback After Deployment Completion

If a regression is discovered after deployment completion, revert the faulty application changes through a pull request and merge into `main`.

GitHub Actions will deploy the restored application code through the existing blue/green pipeline.

Do not manually modify ALB target group weights because ECS owns production traffic routing.

## Limitations

- Pre-cutover validation relies on application health checks rather than a dedicated test listener.
- Both application revisions temporarily consume compute resources during deployment.
- The rollback procedure is documented but has not been exercised through an intentional failed deployment.

## References

- [AWS ECS Blue/Green Deployments](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/deployment-type-blue-green.html)
- [Stopping ECS Service Deployments](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/stop-service-deployment.html)
