# Wait for the distribution image before bumping the chart

## Design

In [release run 47238173355](https://github.com/0ekk/helm-charts/actions/runs/47238173355),
the scheduled version bump selected Distribution v3.1.3. The package passed
schema validation, but the GC scenario Deployment timed out. Reproducing the
install in kind showed that the init container could not pull
`docker.io/library/registry:3.1.3`. Docker Hub still listed 3.1.2, while the
upstream Git repository already had the v3.1.3 tag.

Keep the existing image repository and the same-major Git release selection.
Give charts whose image tags match the bare app version an optional
`0ekk.github.io/upstream-image` annotation naming their image repository.
Before changing either version, check the candidate against the tags that
repository lists. A missing tag defers only that chart until the next scheduled
or manual run. A failed registry query fails the job so an access or network
problem remains visible.

## Implementation record

- `scripts/bump.sh` uses Skopeo and jq for annotated charts. The existing
  workflow receives a changed path only when a bump actually happens. Other
  charts keep their existing release checks.
- The distribution chart opts in at chart version 0.1.2 and retains app version
  3.1.2. The Deployment, GC init container and Helm test use the same image
  selection as before.
- The regression test runs the bump script with a Git tag already present.
  It covers an absent exact image tag, a failed lookup, later publication,
  repeat runs and charts without the new annotation.
- A live Docker Hub lookup deferred the bump and left the chart file intact.
  Both charts passed the package build, Helm lint and strict kubeconform
  validation. The GC, private registry and proxy scenarios passed their Helm
  connection tests in kind with Kubernetes 1.35.0.
