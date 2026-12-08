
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

                    kubectl create namespace ${K8S_NAMESPACE} --dry-run=client -o yaml | kubectl apply -f -

                    kubectl apply -f kubernetes/retail-store.yaml -n ${K8S_NAMESPACE}

                    kubectl set image deployment/ui \
                      ui=${IMAGE_URI} \
                      -n ${K8S_NAMESPACE}

                    kubectl rollout status deployment/ui \
                      -n ${K8S_NAMESPACE} \
                      --timeout=180s
                '''
            }
        }

        stage('Get UI LoadBalancer URL') {
            steps {
                sh '''
                    echo "Waiting for LoadBalancer external address..."

                    for i in $(seq 1 30); do
                        LB_HOST=$(kubectl get service ui \
                          -n ${K8S_NAMESPACE} \
                          -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')

                        if [ -n "$LB_HOST" ]; then
                            echo "UI URL: http://$LB_HOST"
                            exit 0
                        fi

                        sleep 10
                    done

                    echo "LoadBalancer address is still pending."
                    kubectl get service ui -n ${K8S_NAMESPACE}
                '''
            }
        }

        stage('Diagnose UI Error') {
            steps {
                sh '''
                    echo "========== PODS =========="
                    kubectl get pods -n ${K8S_NAMESPACE} -o wide

                    echo "========== DEPLOYMENT =========="
                    kubectl describe deployment ui -n ${K8S_NAMESPACE}

                    echo "========== UI POD LOGS =========="
                    for POD in $(kubectl get pods -n ${K8S_NAMESPACE} -o name); do
                        kubectl logs $POD \
                          -n ${K8S_NAMESPACE} \
                          --all-containers=true \
                          --tail=80
                    done

                    echo "========== SERVICES =========="
                    kubectl get services -n ${K8S_NAMESPACE}

                    echo "========== ALL RETAIL RESOURCES =========="
                    kubectl get all -n ${K8S_NAMESPACE}
                '''
            }
        }
    }

    post {
        always {
            cleanWs()
        }
    }
}
