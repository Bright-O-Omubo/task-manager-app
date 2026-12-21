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

                        sh """
                                set -e
                                TF_HOST_DIR="/var/lib/docker/volumes/jenkins_home/_data/workspace/task-manager_main/Terraform"
                                docker run --rm \
                                -e AWS_ACCESS_KEY_ID \
                                -e AWS_SECRET_ACCESS_KEY \
                                -e AWS_DEFAULT_REGION \
                                -v "\${TF_HOST_DIR}:/workspace" \
                                -w /workspace \
                                hashicorp/terraform:1.10 \
                                init -input=false
                            """

                        echo "Provisioning Infrastructure for application"
                        sh "terraform init -input=false"
                        sh "terraform validate"
                        sh "terraform apply -auto-approve"
                        sh "sleep 10"
                 
                    }
                }
            }
        }
        stage ("Deploy") {

            steps {
                script {

                    instanceId = sh (
                        script: "terraform -chdir=Terraform output -raw instance_id",
                        returnStdout : true 
                    ).trim()

                    command = sh (
                        script : "base64 -w0 docker-compose.yml",
                        returnStdout : true
                    ).trim()

                    instanceCommand = sh ''' 
                                            aws ssm send-command \
                                            --region "${AWS_DEFAULT_REGION}"
                                            --target  ${instanceId} \
                                            ---document-name  AWS-RunShellScript \
                                            --parameters "commands = [
                                                \"echo '${command}' | base64 -d > /home/ubuntu/docker-compose.yml\",
                                                \"chown -R ubuntu:ubuntu /home/ubuntu/docker-compose.yml\",
                                                \"cd /home/ubuntu && docker compose up -d\" "                
                                            ] 
                                            --comment "application deployment using docker compose" 
                                        '''  
                }
            } 
        }
    }
}