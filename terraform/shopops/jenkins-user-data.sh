
#!/bin/bash
set -euxo pipefail

exec > >(tee /var/log/jenkins-user-data.log | logger -t user-data -s 2>/dev/console) 2>&1

# Update system
dnf update -y

# Install Java 21
dnf install -y java-21-amazon-corretto wget curl git unzip

# Install Jenkins
wget -O /etc/yum.repos.d/jenkins.repo \
  https://pkg.jenkins.io/rpm-stable/jenkins.repo

rpm --import https://pkg.jenkins.io/rpm-stable/jenkins.io-2023.key

dnf install -y jenkins

# Install Docker
dnf install -y docker
systemctl enable --now docker

# Allow Jenkins to use Docker
usermod -aG docker jenkins

# Install Trivy
cat > /etc/yum.repos.d/trivy.repo <<'EOF'
[trivy]
name=Trivy repository
baseurl=https://aquasecurity.github.io/trivy-repo/rpm/releases/$releasever/$basearch/
enabled=1
gpgcheck=0
EOF

dnf install -y trivy

# Install kubectl
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
rm -f kubectl

# Install AWS CLI v2
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
./aws/install
rm -rf aws awscliv2.zip

# Configure Jenkins memory
mkdir -p /etc/systemd/system/jenkins.service.d

cat > /etc/systemd/system/jenkins.service.d/override.conf <<'EOF'
[Service]
Environment="JAVA_OPTS=-Xms256m -Xmx768m"
EOF

# Start Jenkins
systemctl daemon-reload
systemctl enable jenkins
systemctl restart jenkins

