# Setup guide: FA23-BDS-042, Assignment 4

Do the steps in order, using your own AWS, GitHub, Docker Hub and Gmail accounts.
**[S1]**, **[S2]** ... mark the screenshots the report needs.

## 1. Accounts and repository
1. Create a GitHub repository and push this folder to it.
2. Docker Hub: Account settings > Personal access tokens > create a Read & Write token.
3. Gmail: turn on 2-Step Verification, then create an App Password.

## 2. AWS machines (Ubuntu 24.04, same subnet)
| | Master | Worker |
|---|---|---|
| Type | t3.large | t3.small |
| Disk | 30 GB | 15 GB |

Security group, attached to both machines:

| Port | Source | Why |
|---|---|---|
| All traffic | this same security group | the machines talk to each other |
| 22 | your IP | SSH |
| 30080, 9090, 3000 | 0.0.0.0/0 | app, Prometheus, Grafana |
| 8080 | 0.0.0.0/0 | Jenkins, for the GitHub webhook |

Do not open 30432 (database) or 9093 (Alertmanager) to the internet.
Allocate an Elastic IP and associate it with the master. Note both private IPs. **[S1]**

These machines cost money while running. Release them after the evaluation, not before.

## 3. K3s
Master:
```bash
curl -sfL https://get.k3s.io | sh -s - server --node-name master --disable traefik
mkdir -p ~/.kube && sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config && sudo chown $USER ~/.kube/config
echo 'export KUBECONFIG=~/.kube/config' >> ~/.bashrc && source ~/.bashrc
sudo cat /var/lib/rancher/k3s/server/node-token
```
Worker:
```bash
curl -sfL https://get.k3s.io | K3S_URL=https://<MASTER_PRIVATE_IP>:6443 K3S_TOKEN=<TOKEN> sh -s - agent --node-name worker
```
Master: `kubectl get nodes -o wide` must show both as Ready. **[S2]**

## 4. Your values, and the first image (master)
```bash
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker $USER      # then log out and back in
git clone <YOUR_REPO_URL> lost-and-found && cd lost-and-found
bash scripts/configure.sh <dockerhub-user> <master-private-ip> <worker-private-ip> <your-gmail>
git diff                           # check, then commit and push
docker login
docker build -t <dockerhub-user>/lost-and-found:latest .
docker push <dockerhub-user>/lost-and-found:latest
```
The Docker Hub repository must be public. **[S3]**

## 5. Deploy the application (master)
```bash
kubectl create secret generic db-secret --from-literal=password="$(openssl rand -hex 16)"
kubectl apply -f k8s/
kubectl get deploy,pods,svc,pvc,hpa -o wide
```
**[S4]** Open `http://<ELASTIC_IP>:30080` and post an item. **[S5]**

Check persistence: `kubectl delete pod -l app=db`, wait for the new pod, reload: the item is still there. **[S6]**

## 6. Monitoring
Both machines (on the worker, copy the script over or clone the repository):
```bash
bash scripts/node-exporter.sh
```
Master, from the repository root:
```bash
bash scripts/monitoring.sh
bash scripts/email.sh <your-gmail> <your-gmail>    # asks for the Gmail App Password
sudo cat /etc/grafana-secret/admin_password        # first Grafana password
```
- Prometheus, `:9090/targets`: all four targets up. **[S7]**
- Also query `probe_success`: both values must be 1. A target can be "up" while its probe fails.
- Prometheus, `:9090/alerts`: four rules in webapp-alerts. **[S8]**
- Grafana, `:3000`: log in as admin with the password shown by the last command.
  The dashboard and data source are already there. **[S9]**
- Grafana: Administration > Users > New user, role **Viewer**, for the evaluation form.

Test an alert: `kubectl scale deploy db-deployment --replicas=0`. The DatabaseDown email
arrives in about 2 minutes. Scale back to 1 and the resolved email follows. **[S10]**

## 7. Load test (master)
```bash
kubectl run load --image=busybox:1.36 --restart=Never -- /bin/sh -c \
  "for i in 1 2 3 4 5 6; do while true; do wget -q -O- http://web-service >/dev/null; done & done; wait"
kubectl get hpa web-hpa --watch
kubectl get pods -o wide           # in a second terminal
```
Take screenshots once there are more than 2 replicas, and of Grafana. **[S11] [S12]**
Then `kubectl delete pod load`. Scaling back down takes about 5 minutes. **[S13]**

## 8. Jenkins (master)
```bash
bash scripts/jenkins.sh
```
1. Open `http://<ELASTIC_IP>:8080`, install the suggested plugins **and the GitHub plugin**,
   and create an admin with a strong password.
2. Manage Jenkins > Credentials: add Username with password, ID `dockerhub`, using the Docker Hub token.
3. New Item > Pipeline > Pipeline script from SCM > Git, your repository URL, branch `*/main`,
   script path `Jenkinsfile`. Tick **GitHub hook trigger for GITScm polling**.
4. Press **Build Now** once. The push trigger works only after a first build. **[S14]**
5. GitHub > Settings > Webhooks: `http://<ELASTIC_IP>:8080/github-webhook/` (keep the last slash),
   content type `application/json`, push events. **[S15]**

## 9. Inject a delay
Set `RESPONSE_DELAY` to 3, commit and push. Expect a build that starts by itself **[S16]**, the panel
rising to about 3 s **[S17]**, and the HighPageResponseTime email **[S18]**. Time it: it must be under 10 minutes.
Set it back to 0, push, and check that the resolved email arrives.

## 10. Before you submit
- [ ] `RESPONSE_DELAY` is 0 on GitHub and the home page is fast
- [ ] `bash scripts/email.sh <your-gmail> qasimalik@gmail.com` was run on the master
- [ ] The instructor is a collaborator on the repository with write access
- [ ] The app, Prometheus and Grafana URLs open from a phone on mobile data
- [ ] The Viewer login works in a private window
- [ ] Google form filled in, report finished
