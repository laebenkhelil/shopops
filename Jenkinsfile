
pipeline {
    agent any

    environment {
        AWS_REGION = 'us-east-1'
        EKS_CLUSTER = 'eks-shopops'
        K8S_NAMESPACE = 'retail'
        IMAGE_TAG = "${BUILD_NUMBER}"
    }

    stages {

        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('AWS Configuration') {
            steps {
                script {
                    env.AWS_ACCOUNT = sh(
                        script: 'aws sts get-caller-identity --query Account --output text',
                        returnStdout: true
                    ).trim()

                    env.ECR_REGISTRY = "${env.AWS_ACCOUNT}.dkr.ecr.${env.AWS_REGION}.amazonaws.com"
                    env.ECR_REPO = "${env.ECR_REGISTRY}/retail-ui"
                    env.IMAGE_URI = "${env.ECR_REPO}:${env.IMAGE_TAG}"
                }

                sh 'aws sts get-caller-identity'
                sh 'echo "Image URI: ${IMAGE_URI}"'
            }
        }

        stage('Build') {
            steps {
                sh '''
                    docker build -t retail-ui:${IMAGE_TAG} src/ui
                    docker tag retail-ui:${IMAGE_TAG} ${IMAGE_URI}
                '''
            }
        }

        stage('Trivy Scan') {
            steps {
                sh '''
                    TMPDIR=/var/tmp trivy image \
                      --severity HIGH,CRITICAL \
                      --exit-code 0 \
                      ${IMAGE_URI}
                '''
            }
        }

        stage('Push to ECR') {
            steps {
                sh '''
                    aws ecr get-login-password --region ${AWS_REGION} |
                    docker login --username AWS --password-stdin ${ECR_REGISTRY}

                    docker push ${IMAGE_URI}
                '''
            }
        }

        stage('Deploy to EKS') {
            steps {
                sh '''
                    aws eks update-kubeconfig \
                      --region ${AWS_REGION} \
                      --name ${EKS_CLUSTER}

                    kubectl create namespace ${K8S_NAMESPACE} \
                      --dry-run=client -o yaml | kubectl apply -f -

                    kubectl apply \
                      -f kubernetes/carts-dynamodb-local.yaml \
                      -n ${K8S_NAMESPACE}

                    kubectl rollout status deployment/carts-db \
                      -n ${K8S_NAMESPACE} \
                      --timeout=120s

                    kubectl apply \
                      -f kubernetes/retail-store.yaml \
                      -n ${K8S_NAMESPACE}

                    kubectl set image deployment/ui \
                      ui=${IMAGE_URI} \
                      -n ${K8S_NAMESPACE}

                    kubectl rollout status deployment/ui \
                      -n ${K8S_NAMESPACE} \
                      --timeout=180s
                '''
            }
        }
    }

    post {
        always {
            echo 'Cleaning Jenkins workspace...'
            cleanWs()
        }

        success {
            echo 'ShopOps UI pipeline completed successfully!'
        }

        failure {
            echo 'ShopOps pipeline failed. Check the Console Output.'
        }
    }
}
