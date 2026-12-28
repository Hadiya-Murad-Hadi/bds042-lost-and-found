#!/usr/bin/env bash
# Installs Jenkins on the master and lets it use Docker and the K3s cluster.
set -euo pipefail
sudo apt-get update
sudo apt-get install -y fontconfig openjdk-21-jre
sudo mkdir -p /etc/apt/keyrings
sudo curl -fsSL -o /etc/apt/keyrings/jenkins-keyring.asc https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key
echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" \
  | sudo tee /etc/apt/sources.list.d/jenkins.list >/dev/null
sudo apt-get update
sudo apt-get install -y jenkins
sudo usermod -aG docker jenkins
sudo install -d -o jenkins -g jenkins -m 700 /var/lib/jenkins/.kube
sudo install -o jenkins -g jenkins -m 600 /etc/rancher/k3s/k3s.yaml /var/lib/jenkins/.kube/config
sudo systemctl restart jenkins
sudo -u jenkins KUBECONFIG=/var/lib/jenkins/.kube/config kubectl get nodes
echo "Initial admin password:"
sudo cat /var/lib/jenkins/secrets/initialAdminPassword
