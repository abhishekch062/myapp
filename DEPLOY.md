# Deploying myapp

Local development runs on **Docker Compose**. Production runs on **Kubernetes**
(designed for **AWS EKS**), with PostgreSQL in-cluster and file uploads on
**Amazon S3**.

- [Local development (Docker Compose)](#local-development-docker-compose)
- [Production (Kubernetes / EKS)](#production-kubernetes--eks)

---

## Local development (Docker Compose)

Everything runs in containers — you don't need Ruby or Postgres installed on
your host.

```bash
docker compose up --build
```

This builds the `development` image target, starts PostgreSQL, waits for it to
be healthy, then creates + migrates the database (`AUTO_DB_PREPARE=true`) and
boots Puma. The app is available at **http://localhost:3000**.

Common commands:

```bash
docker compose run --rm web bin/rails console     # Rails console
docker compose run --rm web bin/rails db:migrate   # run migrations manually
docker compose run --rm web bin/rails test         # run the test suite
docker compose logs -f web                         # tail app logs
docker compose down                                # stop (keeps the DB volume)
docker compose down -v                             # stop and wipe the DB volume
```

Notes:
- Source is bind-mounted, so code edits apply live (no rebuild needed).
- After changing the **Gemfile**, rerun `docker compose build`.
- Postgres is exposed on `localhost:5432` (user `postgres` / pw `postgres`,
  db `myapp_development`) so you can attach a GUI like TablePlus.

---

## Production (Kubernetes / EKS)

### What gets deployed

| Component        | Manifest                     | Notes                                        |
| ---------------- | ---------------------------- | -------------------------------------------- |
| Namespace        | `k8s/00-namespace.yaml`      | `myapp`                                       |
| App secrets      | `k8s/01-secret.example.yaml` | Copy → `01-secret.yaml`, fill in, don't commit |
| Config           | `k8s/02-configmap.yaml`      | Non-secret env (DB host, S3 bucket, region)  |
| PostgreSQL       | `k8s/03-postgres.yaml`       | StatefulSet + PVC + headless Service         |
| Rails web app    | `k8s/04-app.yaml`            | Deployment (2 replicas) + ClusterIP Service  |
| Public ingress   | `k8s/05-ingress.yaml`        | AWS ALB + HTTPS                              |
| Image wiring     | `k8s/kustomization.yaml`     | Sets the image for all pods in one place     |

Database migrations run automatically as an **initContainer** (`db-migrate`,
`rails db:prepare`) on every rollout. Rails holds an advisory lock during
migration, so the 2 replicas never collide.

### Prerequisites (one-time)

1. **An EKS cluster** with `kubectl` pointed at it.
2. **AWS Load Balancer Controller** installed in the cluster (provisions the ALB
   from the Ingress): https://docs.aws.amazon.com/eks/latest/userguide/aws-load-balancer-controller.html
3. **EBS CSI driver + a `gp3` StorageClass** (for the Postgres volume). If your
   cluster's default StorageClass is different, edit `storageClassName` in
   `k8s/03-postgres.yaml` (or remove it to use the default).
4. **An S3 bucket** for uploads, and an **IAM user** with read/write access to
   it (access key + secret).
5. **An ECR repository** to hold the image, and (for HTTPS) an **ACM
   certificate** for your domain.

### Step 1 — Build and push the image to ECR

```bash
ACCOUNT=123456789012
REGION=us-east-1
REPO=$ACCOUNT.dkr.ecr.$REGION.amazonaws.com/myapp

aws ecr create-repository --repository-name myapp --region $REGION   # first time only
aws ecr get-login-password --region $REGION | docker login --username AWS --password-stdin $ACCOUNT.dkr.ecr.$REGION.amazonaws.com

# Build the production image (the "final" stage) for the cluster's architecture.
# EKS nodes are usually x86_64; use --platform to match them.
docker build --platform linux/amd64 -t $REPO:v1 .
docker push $REPO:v1
```

### Step 2 — Fill in configuration

**`k8s/02-configmap.yaml`** — set `AWS_REGION` and `AWS_S3_BUCKET`.

**`k8s/kustomization.yaml`** — set the image:

```yaml
images:
  - name: myapp
    newName: 123456789012.dkr.ecr.us-east-1.amazonaws.com/myapp
    newTag: v1
```

**`k8s/05-ingress.yaml`** — set `host:` to your domain and
`certificate-arn` to your ACM cert ARN.

**Secret** — copy the template and fill it in (this file is git-ignored):

```bash
cp k8s/01-secret.example.yaml k8s/01-secret.yaml
```

Fill the values:

| Key                     | How to get it                             |
| ----------------------- | ----------------------------------------- |
| `RAILS_MASTER_KEY`      | `cat config/master.key`                   |
| `SECRET_KEY_BASE`       | `bin/rails secret`                        |
| `PGPASSWORD`            | `openssl rand -base64 24` (pick a strong one) |
| `AWS_ACCESS_KEY_ID`     | from the IAM user                         |
| `AWS_SECRET_ACCESS_KEY` | from the IAM user                         |

### Step 3 — Deploy

```bash
kubectl apply -k k8s/
```

Watch it come up:

```bash
kubectl -n myapp get pods -w
kubectl -n myapp logs deploy/myapp-web -c db-migrate   # migration output
kubectl -n myapp logs deploy/myapp-web -c web -f       # app logs
```

### Step 4 — Go public

Get the ALB's public hostname, then point your domain at it (a Route 53 ALIAS /
CNAME record):

```bash
kubectl -n myapp get ingress myapp
```

Once DNS resolves and the ACM cert is attached, the app is live at
`https://myapp.example.com`.

### Updating to a new version

```bash
docker build --platform linux/amd64 -t $REPO:v2 . && docker push $REPO:v2
# bump newTag to v2 in k8s/kustomization.yaml, then:
kubectl apply -k k8s/
```

### Operational notes

- **Database backups are your responsibility** with in-cluster Postgres. Add a
  `CronJob` running `pg_dump` to S3, or migrate to **AWS RDS** for managed
  backups and failover (swap the StatefulSet for an RDS endpoint in the
  ConfigMap/Secret — no app code changes needed).
- **Ruby 2.7.8 is end-of-life** (no security patches). Plan an upgrade to Ruby
  3.x; rebuild the image with a newer `RUBY_VERSION` build arg once the app is
  tested against it.
