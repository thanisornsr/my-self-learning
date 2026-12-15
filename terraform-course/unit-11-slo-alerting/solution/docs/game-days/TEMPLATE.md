# Game day: <date>, <what you broke>

## Hypothesis

"If <fault>, then <alert> fires within <time>, and <what users see>."

## Setup

- Environment, image tag, traffic rate (`make traffic` settings).
- Fault: the Terraform change (for example `fail_rate = 0.2`) and the time it was applied.

## Timeline (UTC)

| Time | What happened |
| --- | --- |
| hh:mm | Traffic started |
| hh:mm | Fault applied |
| hh:mm | Short-window alarm went to ALARM |
| hh:mm | Composite alert fired; email received |
| hh:mm | Fault removed |
| hh:mm | Alert cleared |

## Results

- Time from fault to alert. Was that what you predicted? Why or why not?
- Error budget spent (dashboard error ratio x requests during the fault).
- Anything that surprised you.

## Follow-ups

- [ ] Changes to alerts, runbook or code, each with an owner (you).
