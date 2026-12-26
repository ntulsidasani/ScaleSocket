# Deployment module

## Overview and objective

This module will run the containerized ScaleSocket stack on a Linux Azure virtual machine and describe a secure, repeatable release path. The target is a resource-constrained VM around 1 GB RAM and 2 CPU cores, subject to available SKUs. The deployment plan must validate whether the full stack can fit before treating that size as viable.

## Responsibilities

- Provision and secure a Linux VM, configure SSH, and document administrative access.
- Install Docker/Compose using supported instructions and deploy a versioned application image.
- Configure Azure Network Security Groups and host firewall rules to expose only required ports.
- Keep environment variables and secrets out of Git and image layers.
- Add health verification, monitoring, rollback, and resource observation.
- Automate deployment with GitHub Actions where appropriate; document cron as a simpler alternative.
- Track cloud cost and clean up resources when experiments end.

## Technologies and concepts

Azure VM, Linux, SSH, Bash, Docker, Docker Compose, NSGs, host firewall, environment/secret management, GitHub Actions, deployment health checks, rollback, system monitoring, and cloud cost controls.

## Prerequisite knowledge

Linux shell and permissions, SSH keys, IP addresses and ports, Docker basics, Git branches and commits, environment variables, and the difference between cloud NSGs and an operating-system firewall.

## Dependencies on other modules

Depends on a validated server, NGINX, Compose stack, documented ports, health checks, image build, and rollback-compatible versioning. Load-testing provides a baseline and helps judge VM sizing. GitHub Actions needs a repository and narrowly scoped credentials, which are configured outside committed files.

## Implementation plan

1. Choose an Azure region and VM size, estimate disk/network needs, and set a budget or spending alert.
2. Create a Linux VM with SSH-key access; restrict SSH source addresses where practical.
3. Apply NSG and host firewall rules so only SSH from trusted sources and the intended NGINX web port are reachable.
4. Patch the OS, install Docker and Compose from supported sources, and create a non-root deployment workflow where practical.
5. Transfer or pull a versioned image and deploy with a protected environment file or secret store.
6. Start the stack and verify NGINX, each backend health state, HTTP, and WebSocket paths.
7. Monitor VM/container CPU, memory, disk, restarts, and logs; check for OOM events during realistic load.
8. Define rollback to a previous known image/configuration and rehearse it.
9. Configure GitHub Actions with least-privilege secrets and deployment permissions; keep SSH keys and tokens out of repository content and logs.
10. Document cron-based deployment only as an alternative, including its limitations around visibility and locking.
11. Stop or delete experimental resources and disks when no longer needed; verify what Azure resources incur charges.

## Files to create during actual development

- Deployment notes or a runbook in this directory.
- Optional `deployment/deploy.sh` for a carefully validated repeatable remote deploy.
- Optional release/deployment workflow under `.github/workflows/` after target details and credentials are configured.
- Optional environment example containing variable names and safe sample values only.

The repository CI workflow in `.github/workflows/ci.yml` installs the locked Node dependencies, checks JavaScript syntax, validates the Compose file, and builds the application image on pushes and pull requests. It does not publish an image or deploy to Azure. Azure deployment still needs a chosen subscription, region, VM, DNS/TLS plan, and protected deployment credentials; none of those are present in this workspace, so no cloud resources or credential-dependent workflow have been created.

## Inputs and outputs

Inputs include an Azure subscription/region, VM image and size, SSH access, versioned container image, Compose configuration, deployment secrets, NSG/firewall policy, and health criteria. Outputs include a running public service, deployment/health logs, monitored resource data, rollback evidence, and a record of cloud resources and costs.

## Testing and validation

- Test SSH access from an allowed source and confirm disallowed sources cannot connect.
- Inspect NSG and host firewall rules; verify backend container ports are not public.
- Deploy a known image, verify HTTP and WebSocket behavior, and inspect per-instance health.
- Restart services and the VM to verify expected recovery and data persistence.
- Exercise rollback to a previous image and verify health afterward.
- Observe memory, CPU, disk, and container restarts during a controlled load test.
- Confirm secrets are absent from Git, logs, command histories, image layers, and workflow output.
- Check cloud resource inventory and delete unneeded resources after testing.

## Common mistakes and challenges

- Opening Docker or Node.js backend ports directly to the internet.
- Allowing password-based SSH or unrestricted administrative access.
- Treating NSGs as a replacement for the VM firewall or vice versa.
- Placing credentials in source, Compose files, shell command arguments, or CI logs.
- Assuming four replicas plus NGINX, Docker, and monitoring fit comfortably in 1 GB RAM.
- Deploying mutable image tags that make rollback ambiguous.
- Replacing a running version before checking new health.
- Using cron without locking, error reporting, or a clear rollback path.
- Leaving public IPs, disks, or VMs running after an experiment.

## Acceptance criteria

- Only required ports are reachable and administrative access is controlled.
- Deployment uses a known image version and protected configuration.
- HTTP, WebSocket, and health checks pass after deployment.
- Rollback is documented and has been exercised before relying on automation.
- Resource use is monitored and VM suitability is based on measured load.
- Cloud resources and cleanup responsibility are recorded.

## Implementation checklist

- [ ] Select VM size/region and establish cost bounds.
- [ ] Configure SSH, NSG, and host firewall with least exposure.
- [ ] Install Docker/Compose and deploy a versioned stack.
- [ ] Configure secrets outside source control.
- [ ] Verify application health and restart behavior.
- [ ] Measure CPU, memory, disk, and OOM/restart events.
- [ ] Define and rehearse rollback.
- [x] Add CI validation for dependency install, syntax, Compose, and image build.
- [ ] Add credentialed CD after Azure target and protected secrets are configured; validate a full release.
- [ ] Clean up unused Azure resources and document actual costs.
