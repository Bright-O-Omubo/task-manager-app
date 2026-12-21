pipeline {
    agent any 
    environment {
        AWS_ACCESS_KEY_ID = credentials("access-key")
        AWS_SECRET_ACCESS_KEY = credentials("secret-key")
        DOCKER_REPO = "brightdevops/task-manager"
        IMAGE_NAME = "task-manager:${BUILD_NUMBER}"
        REGION = "us-east-1"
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
                dir ("terraform") {
                    script {

                        echo "Provisioning Infrastructure for application"
                        sh "terraform init"
                        sh "terraform validate"
                        sh "terraform apply -auto-approve"
                 
                    }
                }
            }
        }
        stage ("Deploy") {

            steps {
                script {

                    instanceId = sh (
                        script: "terraform -chdir=terraform output -raw instance_id",
                        returnStdout : true 
                    ).trim()

                    command = sh (
                        script : "base64 -w0 docker-compose.yml",
                        returnStdout : true
                    ).trim()

                    instanceCommand = sh ''' 
                                            aws ssm send-command \
                                            --target  ${instanceId} \
                                            ---document-name  AWS-RunShellScript \
                                            --parameters "commands = [
                                                \"echo '${command}' | base64 -d > /home/ubuntu/docker-compose.yml\",
                                                \"chown -R ubuntu:ubuntu /home/ubuntu/docker-compose.yml\",
                                                \"cd /home/ubuntu/docker-compose.yml && docker compose up -d\"                 
                                            ] 
                                            --comment "application deployment using docker compose" 
                                        '''  
                }
            } 
        }
    }
}