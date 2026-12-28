// GitHub -> SonarQube -> Docker images -> Trivy -> Playwright -> Amazon ECR -> Kubernetes
// ECR_REGISTRY, AWS_REGION and APP_HOST are set on the Jenkins container by Ansible.
// On one PC (scripts/local-ci.sh) a local registry and Minikube take the place of ECR and the app server.
pipeline {
  agent any
  options {
    timestamps()
    timeout(time: 25, unit: 'MINUTES')
    disableConcurrentBuilds()
    buildDiscarder(logRotator(numToKeepStr: '15'))
    skipDefaultCheckout()
  }
  environment {
    REGISTRY = "${env.ECR_REGISTRY}"
    TAG      = "${env.BUILD_NUMBER}"
    STACK    = "ui-${env.JOB_BASE_NAME}-${env.BUILD_NUMBER}"
  }
  stages {
    stage('Checkout') {
      steps {
        checkout scm
        sh 'rm -rf reports && mkdir -p reports/ui'
      }
    }
    stage('SonarQube Analysis') {
      steps {
        withCredentials([string(credentialsId: 'sonar-token', variable: 'SONAR_TOKEN')]) {
          // --volumes-from gives the scanner container this workspace. Fails if the quality gate fails.
          sh '''
            docker run --rm --network ci_default --volumes-from jenkins -w "$WORKSPACE" --user "$(id -u):$(id -g)" \
              -e SONAR_HOST_URL=http://sonarqube:9000 -e SONAR_TOKEN -e SONAR_USER_HOME=/tmp/sonar \
              sonarsource/sonar-scanner-cli:latest -Dsonar.projectVersion=$BUILD_NUMBER \
              -Dsonar.scanner.metadataFilePath=/tmp/report-task.txt -Dsonar.working.directory=/tmp/scannerwork \
              -Dsonar.qualitygate.wait=true
          '''
        }
      }
    }
    stage('Build Images') {
      parallel {
        stage('Backend') {
          // The "test" stage of the Dockerfile runs the unit tests.
          steps { sh '''
            docker build --target test app/backend
            docker build --target runtime --build-arg APP_VERSION=$TAG -t $REGISTRY/eventhub-backend:$TAG app/backend
          ''' }
        }
        stage('Frontend') {
          steps { sh 'docker build --build-arg APP_VERSION=$TAG -t $REGISTRY/eventhub-frontend:$TAG app/frontend' }
        }
        stage('UI test runner') {
          steps { sh 'docker build -t eventhub-ui-tests tests' }
        }
      }
    }
    stage('Trivy Image Scan') {
      steps { sh 'bash scripts/trivy-scan.sh $REGISTRY/eventhub-frontend:$TAG $REGISTRY/eventhub-backend:$TAG' }
    }
    stage('UI Tests (Playwright)') {
      steps {
        sh '''
          export POSTGRES_PASSWORD=ci-$BUILD_NUMBER WEB_PORT=18080
          docker compose -p $STACK up -d --no-build --wait --wait-timeout 90
          docker run --rm --network ${STACK}_web --volumes-from jenkins --user "$(id -u):$(id -g)" -e HOME=/tmp \
            -e RESULTS_DIR="$WORKSPACE/reports/ui" eventhub-ui-tests \
            pytest -v -p no:cacheprovider --junitxml="$WORKSPACE/reports/ui/ui-tests.xml"
        '''
      }
      post {
        always {
          junit 'reports/ui/ui-tests.xml'
          sh 'POSTGRES_PASSWORD=x docker compose -p $STACK down -v'
        }
      }
    }
    stage('Push to Registry') {
      steps {
        sh '''
          case $REGISTRY in *.amazonaws.com)
            aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $REGISTRY ;;
          esac
          docker push -q $REGISTRY/eventhub-backend:$TAG
          docker push -q $REGISTRY/eventhub-frontend:$TAG
        '''
      }
    }
    stage('Deploy to Kubernetes') {
      steps {
        sh '''
          if [ -n "$KUBECONFIG" ]; then   # Kubernetes is reachable directly (one PC)
            bash scripts/deploy-k8s.sh $REGISTRY $TAG
          else
            SSH="ssh -i /run/deploy/deploy_key -o UserKnownHostsFile=/run/deploy/known_hosts ubuntu@$APP_HOST"
            tar czf - k8s scripts | $SSH "rm -rf ~/deploy && mkdir ~/deploy && tar xzf - -C ~/deploy"
            $SSH "bash ~/deploy/scripts/deploy-k8s.sh $REGISTRY $TAG"
          fi
          for i in $(seq 1 15); do
            curl -fsS http://$APP_HOST:30080/api/health | tee /dev/stderr | grep -q "\\"version\\":\\"$TAG\\"" && exit 0
            sleep 2
          done
          echo "Build $TAG is not answering"; exit 1
        '''
      }
    }
  }
  post {
    always {
      archiveArtifacts artifacts: 'reports/*.txt, reports/ui/*.png', allowEmptyArchive: true
      sh 'docker image rm $REGISTRY/eventhub-backend:$TAG $REGISTRY/eventhub-frontend:$TAG >/dev/null 2>&1 || true'
    }
  }
}
