# 4. One directory per environment, not workspaces

Status: accepted

## Context

Dev and prod need the same shape with different sizes, and separate state so a
mistake in one can't touch the other. Terraform offers two ways: CLI workspaces
(one folder, one state per workspace name) or one folder per environment.

## Decision

`envs/dev/` and `envs/prod/` are separate root modules with separate state keys.
Both call the same modules in `modules/`. Values that differ are written in each
folder's `main.tf`.

## Consequences

- Which environment a command touches is visible in the path. With workspaces
  it depends on hidden state (`terraform workspace show`), and forgetting to
  switch is a classic way to apply to prod by mistake.
- The folders can differ when they need to (prod could have an extra alarm)
  without `count = terraform.workspace == "prod" ? 1 : 0` tricks.
- CI can give each folder a different IAM role, so the dev pipeline cannot
  change prod at all (Unit 10).
- About 40 lines of module wiring are repeated in each folder. A change to the
  wiring has to be made twice; a change inside a module is made once.
