# AI Questions and Answers
What did you use AI for across the tasks? Answer per task, not in general.
Task1-boiler plate web application and advice on how to structure commit messages
Task2-Structuring and debugging the Dockerfile
Task3-How to setup accounts, instances and configurations in AWS
Task4-Asked how to connect AWS using Aws client to my desktop
Task5-Assisted with coming up with the terraform configuration files and asked where to get certain terraform.tfvar variables
Task6-Debugging the cicd.yaml file
Task7-Advice on how to configure prometheus tools, insight on what the logs mean

2. Which tools did you use? Include any spec-driven development or agent workflow framework, for example Superpowers,
GSD, Spec Kit, OpenSpmeec or BMAD, and describe how the workflow actually ran for you. If you did not use one, tell us how
you structured the work instead.
 I did not use any tool for structuring. I used a step by step approach. Committing the work baased on the tasks
3. Give one example where an AI suggestion improved your work. What did you prompt it with?
 Turning the task requirements into step by step implementation which would seem difficcult without AI.
4. Give one example where AI output was wrong, incomplete or subtly unsafe, such as an over-broad permission, an open port
or a deprecated resource, and how you caught it.
 I flagged the hard-coded db-password in cicd.yaml which is a security risk
5. Name two decisions you made without AI, and why you trusted your own judgment there. 
Exposing docker commands through npm and i suggested creation of scripts dev.sh and prod.sh that will automate the docker commands on running. 
Use of a temporary .env filewhen i spotted the hardcoded test password in cicd.yaml

6. Point us at one part of your code, configuration or infrastructure you would struggle to defend, and tell us why.
IMporting AWS infrastracture to terraform, which values from the instances are placed in what section of the terraform.tfvars but i ran read-only commands in aws cloud shell so that i can see which ones matched with the outputs from the variables.S