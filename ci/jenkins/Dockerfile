# Jenkins with the Docker CLI and AWS CLI; all settings and jobs come from casc.yaml.
FROM jenkins/jenkins:lts-jdk21
USER root
COPY --from=docker:28-cli /usr/local/bin/docker /usr/local/bin/docker
COPY --from=docker:28-cli /usr/local/libexec/docker/cli-plugins /usr/local/libexec/docker/cli-plugins
RUN apt-get update && apt-get install -y --no-install-recommends unzip openssh-client \
 && curl -fsSLo /tmp/aws.zip https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip \
 && unzip -q /tmp/aws.zip -d /tmp && /tmp/aws/install && rm -rf /tmp/aws* /var/lib/apt/lists/*
USER jenkins
COPY plugins.txt /usr/share/jenkins/ref/plugins.txt
RUN jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt
# Only used when Jenkins and Kubernetes run on the same PC.
COPY --from=registry.k8s.io/kubectl:v1.34.0 /bin/kubectl /usr/local/bin/kubectl
COPY casc.yaml /usr/share/jenkins/casc.yaml
ENV CASC_JENKINS_CONFIG=/usr/share/jenkins/casc.yaml JAVA_OPTS="-Djenkins.install.runSetupWizard=false"
