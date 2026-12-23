pipeline {
    agent any 
    environment {
        AWS_ACCESS_KEY_ID = credentials("access-key")
        AWS_SECRET_ACCESS_KEY = credentials("secret-key")
        AWS_DEFAULT_REGION = "us-east-1"
        DOCKER_REPO = "brightdevops/task-manager"
        IMAGE_NAME = "task-manager:${BUILD_NUMBER}"
        
    } 
    stages {

        stage("imageBuild") {
            steps{
                script {
                    echo "building docker image for application"

                    sh "docker build -t ${IMAGE_NAME} ."

                }
            }

        }
        stage ("imagePush") {
            steps {
                script {
                    withCredentials ([
                        usernamePassword (
                            credentialsId : 'dockerhub-creds',
                            usernameVariable : 'USR',
                            passwordVariable : 'PWD'
                        )
                    ]) {
                        sh """
                            echo pushing artifact to registry
                            docker tag ${IMAGE_NAME}  ${DOCKER_REPO}:${BUILD_NUMBER}
                            echo ${PWD} | docker login -u ${USR} --password-stdin 
                            docker push ${DOCKER_REPO}:${BUILD_NUMBER}
                        """
                    }
                }
            }
            
        }
        stage ("terraformInit") {
          
            steps {
                dir ("Terraform") {
                    script {

                        echo "Provisioning Infrastructure for application"
                        sh """
                            set -e
                            TF_HOST_DIR="/var/lib/docker/volumes/jenkins_home/_data/workspace/task-manager_main/Terraform"
                            docker run --rm \
                            --entrypoint /bin/sh \
                            -e AWS_ACCESS_KEY_ID \
                            -e AWS_SECRET_ACCESS_KEY \
                            -e AWS_DEFAULT_REGION \
                            -v "\${TF_HOST_DIR}:/workspace" \
                            -w /workspace \
                            hashicorp/terraform:1.10 \
                            -c '

                                terraform init -input=false
                                terraform validate
                                terraform apply -input=false --auto-approve

                            '
                        """
                 
                    }
                }
            }
        }
        stage ("Deploy") {

            steps {
                script {
                    
                    def instanceId = sh (
                        script : """
                        
                            docker run --rm \
                            --entrypoint /bin/sh \
                            -e AWS_ACCESS_KEY_ID \
                            -e AWS_SECRET_ACCESS_KEY \
                            -e AWS_DEFAULT_REGION \
                            -v /var/lib/docker/volumes/jenkins_home/_data/workspace/task-manager_main/Terraform:/workspace \
                            -w /workspace \
                            hashicorp/terraform:1.10 \
                            -c 'terraform output -raw instance_id'
                         
                        """,
                        returnStdout : true 
                    ).trim()

                    def compose = sh (
                        script : "base64 -w0 docker-compose.yml",
                        returnStdout : true
                    ).trim()

                    def command = sh ''' 
                        docker run --rm \
                        amazon/aws-cli:latest \
                        ssm send-command \
                        --region "${AWS_DEFAULT_REGION}" \
                        --instance-ids ${instanceId} \
                        ---document-name  AWS-RunShellScript \
                        -v /var/lib/docker/volumes/jenkins_home/_data/workspace/task-manager_main/Terraform:/workspace
                        -w /workspace
                        --parameters "commands = [

                            \"echo '${compose}' | base64 -d > /home/ssm-user/docker-compose.yml\",
                            \"chown -R ssm-user:ssm-user /home/ssm-user/docker-compose.yml\",
                            \"cd /home/ubuntu && docker compose up -d\" "   

                        ] \

                        --comment "application deployment using docker compose" 
                    ''' 
                    
                    sh """
                        docker run --rm \
                        amazon/aws-cli:latest \
                        ssm get-command-invocation \
                        --region "${AWS_DEFAULT_REGION}" \
                        --document-name AWS-RunShellScript
                        --instance-ids "${instanceId}" \
                        --command-id "${command}" 
                    
                    """
                }
            } 
        }
    }
}
