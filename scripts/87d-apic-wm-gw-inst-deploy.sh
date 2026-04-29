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
	PrintLn "Syntax: 87d-apic-extra-wm-gw-deploy.sh [-h|b|t|n|i|e|d|y|s]" "MAGENTA"
	PrintLn "Options:" "GREEN"
	PrintLn "   h     Print this Help." "CYAN"
	PrintLn "   b     Provide SC Name directly." "CYAN"
    PrintLn "   t     Provide SC Type (ODF | TZEXT | ROKS)." "CYAN"
	PrintLn "   n     Provide wM API Gateway Namespace value." "CYAN"
	PrintLn "   i     Provide wM API Gateway Instance name." "CYAN"
	PrintLn "   y     Enable Dry-Run mode." "CYAN"
	PrintLn "   s     Enable Save Manifest." "CYAN"
}

############################################################
############################################################
# Main program                                             #
############################################################
############################################################

PrintLn "Deploy wM API Gateway instance." "YELLOW"

############################################################
# Set default values for variables                         #
############################################################
if [ -z "$OCP_TYPE" ]; then
    SC_TYPE="TZEXT"
else
    SC_TYPE=$OCP_TYPE
fi
INST_NAME="wmapigateway"
NS_NAME="tools"
OCP_BLOCK_STORAGE=""
SC_NAME=""
SAVE_MANIFEST="NO"
DRY_RUN="NO"

############################################################
# Process the input options. Add options as needed.        #
############################################################
OPTSTRING=":n:t:b:i:ysh"
# Get the options
while getopts ${OPTSTRING} option; do
	case $option in
		h) # Display Help
			Help
			exit;;
		s) # Enable save manifest
			PrintLn "INFO: Save Manifest enabled" "YELLOW"
			SAVE_MANIFEST="YES";;
		y) # Enable dry-run mode
			PrintLn "INFO: Execute in Dry-Run mode" "YELLOW"
			DRY_RUN="YES";;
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
		t) # Update type value
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			SC_TYPE=$(echo "$OPTARG" | tr '[:lower:]' '[:upper:]');;
		b) # Update storage class name
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			SC_NAME=$OPTARG;;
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
ValidateOpDeployed "apiconnect"
ValidateNS "$NS_NAME" 
ValidateSC "$SC_TYPE" "$SC_NAME"
PressEnter

#########################
# DEPLOY WM API GATEWAY #
#########################
PrintLn "Defining wM API Gateway Admin password..." "BLUE"
if [[ -z "$(oc get secret wmapigateway-admin-secret -n ${NS_NAME} --no-headers --ignore-not-found=true)" ]]; then
	oc create secret generic wmapigateway-admin-secret --from-literal=password="mypassword"
else
	PrintLn "wM API Gateway wmapigateway-admin-secret already exists in namespace $NS_NAME" "GREEN"
fi

PrintLn "Getting info from CSV..." "BLUE"
SUB_NAME=$(oc get deployment ibm-apiconnect -n openshift-operators -o jsonpath='{.metadata.labels.olm\.owner}')
INST_VER=$(oc get csv $SUB_NAME -n openshift-operators -o json | jq -r '.metadata.annotations."alm-examples" | fromjson | .[] | select(.kind == "WMAPIGatewayCluster") | .spec.version')
INST_LIC=$(oc get csv $SUB_NAME -n openshift-operators -o json | jq -r '.metadata.annotations."alm-examples" | fromjson | .[] | select(.kind == "WMAPIGatewayCluster") | .spec.license.license')

PrintLn "Preparing YAML file..." "BLUE"
STACK_HOST="apps."$(oc get dnses.config.openshift.io cluster -o jsonpath='{.spec.baseDomain}')
( echo "cat <<EOF" ; cat instances/common/43-apic-wm-gwy-instance.yaml ;) | \
    INST_NAME=${INST_NAME} \
	INST_VER=${INST_VER} \
	INST_LIC=${INST_LIC} \
    STACK_HOST=${STACK_HOST} \
	OCP_BLOCK_STORAGE=${OCP_BLOCK_STORAGE} \
    sh > apic-wm-gwy-instance.yaml
#envsubst < instances/common/43-apic-wm-gwy-instance.yaml > apic-wm-gwy-instance.yaml

if [ $DRY_RUN == "YES" ]; then
	PrintLn "Skipping instance deployment. Executed in Dry-Run mode..." "BLUE"
else
	PrintLn "Creating wM API Gateway instance..." "BLUE"
	oc apply -f apic-wm-gwy-instance.yaml -n ${NS_NAME}
fi

if [ $SAVE_MANIFEST == "YES" ]; then
	SaveManifest "apic-wm-gwy-instance"
fi

PrintLn "Cleaning up temp file..." "BLUE"
rm -f apic-wm-gwy-instance.yaml

PrintLn "Done! Check progress..." "GREEN"