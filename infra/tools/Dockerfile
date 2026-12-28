# Terraform, Ansible and the AWS CLI, so nothing has to be installed on the PC.
FROM hashicorp/terraform:1.13 AS terraform
FROM python:3.13-slim
RUN apt-get update && apt-get install -y --no-install-recommends openssh-client git && rm -rf /var/lib/apt/lists/*
RUN pip install --no-cache-dir "ansible-core==2.19.*" awscli
# From GitHub, because the Galaxy server is often unavailable.
RUN ansible-galaxy collection install git+https://github.com/ansible-collections/ansible.posix.git,2.1.0
COPY --from=terraform /bin/terraform /usr/local/bin/terraform
WORKDIR /project
