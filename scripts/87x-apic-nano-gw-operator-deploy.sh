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
	PrintLn "Syntax: 87x-apic-nano-gw-operator-deploy.sh [-h|n|i]" "MAGENTA"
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

PrintLn "Deploy Nano Gateway operator." "YELLOW"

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

################################
# DEPLOY NANO GATEWAT OPERATOR #
################################
PrintLn "Getting OCP Version..." "BLUE"
oc version -o json > ocp_info.json
TMP_STR=$(jq -r '.openshiftVersion' ocp_info.json)
OCP_CURR_VER="${TMP_STR%.*}"
OCP_MIN_VER="4.19"
if (( $(echo "$OCP_CURR_VER < $OCP_MIN_VER" | bc -l) )); then
	PrintLn "Installing the API Gateway..." "BLUE"
    oc apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml
else
    PrintLn "OCP is at the right version, the API Gateway is already available..." "GREEN"
fi
rm -f ocp_info.json

PrintLn "Deploying Nano Gateway CRDs..." "BLUE"
oc apply -f resources/70d-apic-nano-gwy-crds.yaml

PrintLn "Preparing YAML file..." "BLUE"
( echo "cat <<EOF" ; cat resources/70e-apic-nano-gwy-operator.yaml ;) | \
    NS_NAME=${NS_NAME} \
    sh > apic-nano-gwy-operator.yaml

PrintLn "Deploying Nano Gateway operator..." "BLUE"
oc apply -f apic-nano-gwy-operator.yaml

PrintLn "Waiting for Operator to be ready..." "BLUE"
while ! oc wait --for=jsonpath='{.status.conditions[0].status}'=True \
      deployment/datapower-nano-operator -n $NS_NAME 2>/dev/null; do 
	sleep 5
done

PrintLn "Enabling WildCards for Routes..." "BLUE"
oc patch ingresscontroller default -n openshift-ingress-operator --type=merge -p '{"spec":{"routeAdmission":{"wildcardPolicy":"WildcardsAllowed"}}}'

PrintLn "Cleaning up temp file..." "BLUE"
rm -f apic-nano-gwy-operator.yaml

PrintLn "Nano Gateway operator is Ready..." "GREEN"