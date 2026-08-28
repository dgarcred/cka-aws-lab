.SILENT:

PROFILE    := default
REGION     := eu-north-1
ACCOUNT_ID := $(shell AWS_PROFILE=$(PROFILE) aws sts get-caller-identity --region $(REGION) --query Account --output text)
OWNER      := dgarcred
BUCKET     := $(OWNER)-terraform-state-$(ACCOUNT_ID)-$(REGION)-an
PROJECT 	:= cka-lab
ENV        ?= dev
TF_DIR     := terraform/environments/$(ENV)


export AWS_PROFILE := $(PROFILE)

# --- TERRAFORM COMMANDS ---
init:
	echo "Initializing Terraform in directory: $(TF_DIR) with backend bucket: $(BUCKET)"
	terraform -chdir=$(TF_DIR) init \
	  -backend-config="bucket=$(BUCKET)" \
	  -backend-config="backend.hcl"

validate:
	echo "Validating Terraform configuration in directory: $(TF_DIR)"
	terraform -chdir=$(TF_DIR) validate

plan:
	echo "Planning Terraform changes in directory: $(TF_DIR) with environment: $(ENV)"
	terraform -chdir=$(TF_DIR) plan -var-file=$(ENV).tfvars

apply:
	echo "Applying Terraform changes in directory: $(TF_DIR) with environment: $(ENV)"
	terraform -chdir=$(TF_DIR) apply -var-file=$(ENV).tfvars -auto-approve

destroy:
	echo "Destroying Terraform-managed infrastructure in directory: $(TF_DIR) with environment: $(ENV)"
	terraform -chdir=$(TF_DIR) destroy -var-file=$(ENV).tfvars

fmt:
	echo "Formatting Terraform configuration files in directory: $(TF_DIR)"
	terraform -chdir=$(TF_DIR) fmt -recursive

output:
	echo "Displaying Terraform outputs in directory: $(TF_DIR)"
	terraform -chdir=$(TF_DIR) output

# --- AWS EC2 COMMANDS ---
ec2-describe-instances:
	echo "Describing EC2 instances for profile: $(PROFILE) in region: $(REGION) with tag Name: $(PROJECT)-$(ENV)-*"
	aws ec2 describe-instances \
		--profile $(PROFILE) \
		--region $(REGION) \
		--filters "Name=tag:Name,Values=$(PROJECT)-$(ENV)-*" \
		--query 'Reservations[].Instances[].{Name:Tags[?Key==`Name`].Value|[0],InstanceId:InstanceId,PrivateIP:PrivateIpAddress,PublicIP:PublicIpAddress,State:State.Name}' \
		--output table

stop:
	echo "Stopping EC2 instances for profile: $(PROFILE) in region: $(REGION) with tag Name: $(PROJECT)-$(ENV)-*"
	aws ec2 stop-instances \
	  --region $(REGION) \
	  --instance-ids $(shell terraform -chdir=$(TF_DIR) output -json instance_ids | jq -r '.[]')

start:
	echo "Starting EC2 instances for profile: $(PROFILE) in region: $(REGION) with tag Name: $(PROJECT)-$(ENV)-*"
	aws ec2 start-instances \
	  --region $(REGION) \
	  --instance-ids $(shell terraform -chdir=$(TF_DIR) output -json instance_ids | jq -r '.[]')

# --- AWS SSO/SSM COMMANDS ---
sso-login:
	echo "Logging in to AWS SSO for profile: $(PROFILE)"
	aws sso login \
		--profile $(PROFILE) 

ssm-describe-instance-information:
	echo "Describing instance information for profile: $(PROFILE) in region: $(REGION)"
	aws ssm describe-instance-information \
		--profile $(PROFILE) \
		--region $(REGION) \
		--query 'InstanceInformationList[].{InstanceId:InstanceId,PlatformName:PlatformName,PlatformVersion:PlatformVersion,AgentVersion:AgentVersion,LastPingDateTime:LastPingDateTime,PingStatus:PingStatus}' \
		--output table

ssm-connect-master-1:
	echo "Connecting to master node with ID: $(MASTER_1_ID)"
	MASTER_1_ID := $(shell terraform -chdir=$(TF_DIR) output -json master_nodes | jq -r 'to_entries[0].value.id')
	aws ssm start-session \
		--profile $(PROFILE) \
		--region $(REGION) \
		--target $(MASTER_1_ID)

ssm-connect-worker-1:
	echo "Connecting to worker node with ID: $(WORKER_1_ID)"
	WORKER_1_ID := $(shell terraform -chdir=$(TF_DIR) output -json worker_nodes | jq -r 'to_entries[0].value.id')
	aws ssm start-session \
		--profile $(PROFILE) \
		--region $(REGION) \
		--target $(WORKER_1_ID)

ssm-connect-worker-2:
	echo "Connecting to worker node with ID: $(WORKER_2_ID)"
	WORKER_2_ID := $(shell terraform -chdir=$(TF_DIR) output -json worker_nodes | jq -r 'to_entries[1].value.id')
	aws ssm start-session \
		--profile $(PROFILE) \
		--region $(REGION) \
		--target $(WORKER_2_ID)
