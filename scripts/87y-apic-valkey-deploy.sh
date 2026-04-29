#!/bin/bash
source ./scripts/00-cp4i-functions.sh

############################################################
# Help                                                     #
############################################################
Help()
{
	# Display Help
	PrintLn "This script requires the following utilities installed in your workstation:" "MAGENTA"
	PrintLn "   oc" "YELLOW"
	PrintLn "   jq" "YELLOW"
	PrintLn "Syntax: 87y-apic-valkey-deploy.sh [-h|n|i]" "MAGENTA"
	PrintLn "Options:" "GREEN"
	PrintLn "   h     Print this Help." "CYAN"
	PrintLn "   n     Provide Valkey Namespace value." "CYAN"
	PrintLn "   i     Provide Valkey Instance name." "CYAN"
}

############################################################
############################################################
# Main program                                             #
############################################################
############################################################

PrintLn "Deploy Valkey instance." "YELLOW"

############################################################
# Set default values for variables                         #
############################################################
INST_NAME="valkey"
NS_NAME="tools"
SAVE_MANIFEST="NO"
DRY_RUN="NO"

############################################################
# Process the input options. Add options as needed.        #
############################################################
OPTSTRING=":n:i:h"
# Get the options
while getopts ${OPTSTRING} option; do
	case $option in
		h) # Display Help
			Help
			exit;;
		n) # Update namespace value
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			NS_NAME=$OPTARG;;
		i) # Update instance value
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			INST_NAME=$OPTARG;;
		:) # 
			PrintLn "ERROR: Option -$OPTARG requires an argument." "RED"
			Help
			exit 1;;
	  	?) # Invalid option
			PrintLn "ERROR: Invalid option: -$OPTARG" "RED"
			Help
			exit 1;;
    	*) #
      		PrintLn "ERROR: This should not happen." "RED"
			Help
      		exit 1;;
	esac
done

PrintLn "Checking pre-requisites..." "BLUE"
ValidateJQ
ValidateOC
ValidateNS "$NS_NAME" 
PressEnter

#########################
# DEPLOY WM API GATEWAY #
#########################
PrintLn "Deploying Valkey CRDs..." "BLUE"
oc apply --server-side -f resources/70a-apic-valkey-crds.yaml

PrintLn "Preparing YAML file..." "BLUE"
( echo "cat <<EOF" ; cat resources/70b-apic-valkey-operator.yaml ;) | \
    NS_NAME=${NS_NAME} \
    sh > apic-valkey-operator.yaml

PrintLn "Deploying Valkey operator..." "BLUE"
oc apply --server-side --force-conflicts -f apic-valkey-operator.yaml
PrintLn "Waiting for Operator to be ready..." "BLUE"
while ! oc wait --for=jsonpath='{.status.conditions[0].status}'=True \
      deployment/valkey-operator -n $NS_NAME 2>/dev/null; do 
	sleep 5
done

PrintLn "Defining Valkey Admin password..." "BLUE"
if [[ -z "$(oc get secret valkey-secret -n ${NS_NAME} --no-headers --ignore-not-found=true)" ]]; then
	oc create secret generic valkey-secret -n $NS_NAME --from-literal=username=default --from-literal=password=admin
else
	PrintLn "Valkey valkey-secret already exists in namespace $NS_NAME" "GREEN"
fi

PrintLn "Deploying Valkey instance..." "BLUE"
oc apply -f resources/70c-apic-valkey-standalone-cr.yaml -n $NS_NAME

PrintLn "Cleaning up temp file..." "BLUE"
rm -f apic-valkey-operator.yaml

PrintLn "Done! Check progress..." "GREEN"