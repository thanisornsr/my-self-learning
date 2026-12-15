# Service level objective

## SLI

The fraction of requests answered without a 5xx, measured at the load balancer:

    availability = 1 - (HTTPCode_Target_5XX_Count + HTTPCode_ELB_5XX_Count) / RequestCount

Measured at the load balancer, not inside the service, so it also counts the
requests the service never saw: a 503 because no task was healthy, or a 502
because a task died mid-response.

4xx responses are not errors here. A client asking for a page that doesn't exist
is not the service failing.

## SLO

**99.5% of requests over a rolling 30 days.** Error budget: 0.5% of requests.

Why 99.5% and not 99.9%:

- One region, plain HTTP, one or two small tasks, and nobody on call at night.
  99.9% allows about 43 minutes of full outage a month; one bad deploy that takes
  20 minutes to notice and roll back would spend half of it.
- 99.5% allows about 3.6 hours of full outage in 30 days. That is room for a few
  bad deploys and a game day, while still catching a real problem.
- The environments are destroyed every night. The SLI is request-based, so
  hours with no traffic count neither for nor against the budget.

## Alerts

From the Google SRE Workbook, "Alerting on SLOs" (multiwindow, multi-burn-rate):

| Alert | Burn rate | Long window | Short window | Error ratio threshold | Budget spent before it fires | Action |
| --- | --- | --- | --- | --- | --- | --- |
| fast burn | 14.4 | 1 hour | 5 minutes | 7.2% | 2% | page |
| slow burn | 6 | 6 hours | 30 minutes | 3% | 5% | ticket |

Adapted from the Workbook's table, which pages on both and adds a third alert
(burn rate 1 over 3 days and 6 hours, ticket):

- Slow burn is a ticket, not a page: nobody is on call for this service.
- No 3-day alert: the environments are destroyed every night, so a 3-day window
  never fills. A service that runs continuously should have it.

A burn rate of 1 spends exactly the whole budget in 30 days. The long window
says the problem is big enough to matter; the short window says it is still
happening, so the alert clears soon after a fix.

Windows with fewer than 20 requests count as 0% errors, so three requests with
one failure don't page anyone.

Separate, non-SLO alerts: p99 latency above 500 ms for 15 minutes, and no
healthy task for 3 minutes.

## Not covered

- Latency is alerted on, but has no SLO and no budget.
- Requests that never reach the load balancer (DNS, network outside AWS) are invisible here.
