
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

                    echo "========== CREATE NAMESPACE =========="

                    kubectl create namespace ${K8S_NAMESPACE} \
                      --dry-run=client -o yaml | kubectl apply -f -

                    echo "========== DEPLOY CARTS DYNAMODB LOCAL =========="

                    kubectl apply \
                      -f kubernetes/carts-dynamodb-local.yaml \
                      -n ${K8S_NAMESPACE}

                    kubectl rollout status deployment/carts-db \
                      -n ${K8S_NAMESPACE} \
                      --timeout=120s

                    echo "========== APPLY RETAIL APPLICATION =========="

                    kubectl apply \
                      -f kubernetes/retail-store.yaml \
                      -n ${K8S_NAMESPACE}

                    echo "========== UPDATE UI IMAGE =========="

                    kubectl set image deployment/ui \
                      ui=${IMAGE_URI} \
                      -n ${K8S_NAMESPACE}

                    echo "========== WAIT FOR UI =========="

                    kubectl rollout status deployment/ui \
                      -n ${K8S_NAMESPACE} \
                      --timeout=180s

                    echo "========== DEPLOYMENTS =========="

                    kubectl get deployments -n ${K8S_NAMESPACE}

                    echo "========== PODS =========="

                    kubectl get pods -n ${K8S_NAMESPACE} -o wide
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
                            echo "================================="
                            echo "UI URL: http://$LB_HOST"
                            echo "================================="
                            exit 0
                        fi

                        sleep 10
                    done

                    echo "LoadBalancer address is still pending."

                    kubectl get service ui -n ${K8S_NAMESPACE}
                '''
            }
        }

        stage('Diagnose Application') {
            steps {
                sh '''
                    echo "========== ALL PODS =========="

                    kubectl get pods \
                      -n ${K8S_NAMESPACE} -o wide

                    echo "========== ALL SERVICES =========="

                    kubectl get services \
                      -n ${K8S_NAMESPACE}

                    echo "========== ALL DEPLOYMENTS =========="

                    kubectl get deployments \
                      -n ${K8S_NAMESPACE}

                    echo "========== ALL STATEFULSETS =========="

                    kubectl get statefulsets \
                      -n ${K8S_NAMESPACE}

                    echo "========== CARTS CURRENT LOGS =========="

                    kubectl logs deployment/carts \
                      -n ${K8S_NAMESPACE} \
                      --all-containers=true \
                      --tail=100 || true

                    echo "========== CARTS PREVIOUS LOGS =========="

                    kubectl logs deployment/carts \
                      -n ${K8S_NAMESPACE} \
                      --all-containers=true \
                      --previous \
                      --tail=100 || true

                    echo "========== CARTS DETAILS =========="

                    kubectl describe deployment carts \
                      -n ${K8S_NAMESPACE}

                    echo "========== CATALOG CURRENT LOGS =========="

                    kubectl logs deployment/catalog \
                      -n ${K8S_NAMESPACE} \
                      --all-containers=true \
                      --tail=100 || true

                    echo "========== CATALOG PREVIOUS LOGS =========="

                    kubectl logs deployment/catalog \
                      -n ${K8S_NAMESPACE} \
                      --all-containers=true \
                      --previous \
                      --tail=100 || true

                    echo "========== CATALOG DETAILS =========="

                    kubectl describe deployment catalog \
                      -n ${K8S_NAMESPACE}

                    echo "========== UI LOGS =========="

                    kubectl logs deployment/ui \
                      -n ${K8S_NAMESPACE} \
                      --all-containers=true \
                      --tail=100 || true

                    echo "========== ALL RETAIL RESOURCES =========="

                    kubectl get all -n ${K8S_NAMESPACE}

                    echo "========== RECENT EVENTS =========="

                    kubectl get events \
                      -n ${K8S_NAMESPACE} \
                      --sort-by=.lastTimestamp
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
