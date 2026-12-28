// GitHub push -> build image -> push to Docker Hub -> roll out on K3s
pipeline {
  agent any

  triggers { githubPush() }

  options {
    disableConcurrentBuilds()
    timeout(time: 8, unit: 'MINUTES')
  }

  environment {
    IMAGE      = 'hadiyamuradhadi/lost-and-found'
    KUBECONFIG = '/var/lib/jenkins/.kube/config'
  }

  stages {
    stage('Check RESPONSE_DELAY') {
      steps {
        sh '''
          echo "RESPONSE_DELAY is $(cat RESPONSE_DELAY)"
          tr -d '[:space:]' < RESPONSE_DELAY | grep -Eq '^([0-9]+([.][0-9]*)?|[.][0-9]+)$'
        '''
      }
    }

    stage('Build image') {
      steps {
        sh 'docker build -t $IMAGE:$BUILD_NUMBER -t $IMAGE:latest .'
      }
    }

    stage('Push to Docker Hub') {
      steps {
        withCredentials([usernamePassword(credentialsId: 'dockerhub',
                                          usernameVariable: 'HUB_USER',
                                          passwordVariable: 'HUB_TOKEN')]) {
          sh '''
            echo "$HUB_TOKEN" | docker login -u "$HUB_USER" --password-stdin
            docker push $IMAGE:$BUILD_NUMBER
            docker push $IMAGE:latest
          '''
        }
      }
    }

    stage('Roll out on K3s') {
      steps {
        sh '''
          kubectl set image deployment/web-deployment web=$IMAGE:$BUILD_NUMBER
          kubectl rollout status deployment/web-deployment --timeout=180s
        '''
      }
    }
  }

  post {
    always { sh 'docker logout || true' }
  }
}
