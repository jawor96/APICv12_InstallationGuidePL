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
	PrintLn "Syntax: 87i-apic-wm-dev-portal-deploy.sh [-h|b|t|n|i|e|d|y|s]" "MAGENTA"
	PrintLn "Options:" "GREEN"
	PrintLn "   h     Print this Help." "CYAN"
	PrintLn "   b     Provide SC Name directly." "CYAN"
    PrintLn "   t     Provide SC Type (ODF | TZEXT | ROKS)." "CYAN"
	PrintLn "   n     Provide wM API Gateway Namespace value." "CYAN"
	PrintLn "   i     Provide wM API Gateway Instance name." "CYAN"
	PrintLn "   e     Provide APIC Namespace value." "CYAN"
	PrintLn "   d     Provide APIC Instance name." "CYAN"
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
INST_NAME="wm-devportal"
NS_NAME="tools"
DINST_NAME="analytics"
DNS_NAME="tools"
OCP_BLOCK_STORAGE=""
SC_NAME=""
SAVE_MANIFEST="NO"
DRY_RUN="NO"

############################################################
# Process the input options. Add options as needed.        #
############################################################
OPTSTRING=":n:t:b:i:e:d:ysh"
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
		e) # Update namespace value
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			DNS_NAME=$OPTARG;;
		d) # Update instance value
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			DINST_NAME=$OPTARG;;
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

#Force same namespace install
DNS_NAME=$NS_NAME
PrintLn "Checking pre-requisites..." "BLUE"
ValidateJQ
ValidateOC
ValidateOpDeployed "apiconnect"
ValidateNS "$NS_NAME" 
ValidateNS "$DNS_NAME" "NOKEY" "EXTRA"
ValidateInstance "$DINST_NAME" "AnalyticsCluster" "$DNS_NAME"
ValidateSC "$SC_TYPE" "$SC_NAME"
PressEnter

#########################
# DEPLOY WM API GATEWAY #
#########################
PrintLn "Getting info from CSV..." "BLUE"
SUB_NAME=$(oc get deployment ibm-apiconnect -n openshift-operators -o jsonpath='{.metadata.labels.olm\.owner}')
INST_VER=$(oc get csv $SUB_NAME -n openshift-operators -o json | jq -r '.metadata.annotations."alm-examples" | fromjson | .[] | select(.kind == "DevPortalCluster") | .spec.version')
INST_LIC=$(oc get csv $SUB_NAME -n openshift-operators -o json | jq -r '.metadata.annotations."alm-examples" | fromjson | .[] | select(.kind == "DevPortalCluster") | .spec.license.license')

PrintLn "Preparing YAML file..." "BLUE"
STACK_HOST="apps."$(oc get dnses.config.openshift.io cluster -o jsonpath='{.spec.baseDomain}')
( echo "cat <<EOF" ; cat instances/common/48-apic-wm-dev-portal-instance.yaml ;) | \
    INST_NAME=${INST_NAME} \
	INST_VER=${INST_VER} \
	INST_LIC=${INST_LIC} \
	A7S_NAME=${DINST_NAME} \
	DNS_NAME=${DNS_NAME} \
    STACK_HOST=${STACK_HOST} \
	OCP_BLOCK_STORAGE=${OCP_BLOCK_STORAGE} \
    sh > apic-wm-dev-portal-instance.yaml

if [ $DRY_RUN == "YES" ]; then
	PrintLn "Skipping instance deployment. Executed in Dry-Run mode..." "BLUE"
else
	PrintLn "Creating wM API Dev Portal instance..." "BLUE"
	oc apply -f apic-wm-dev-portal-instance.yaml -n ${NS_NAME}
fi

if [ $SAVE_MANIFEST == "YES" ]; then
	SaveManifest "apic-wm-dev-portal-instance"
fi

PrintLn "Cleaning up temp file..." "BLUE"
rm -f apic-wm-dev-portal-instance.yaml

PrintLn "Done! Check progress..." "GREEN"