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
	PrintLn "Syntax: 87h-apic-fed-mgmt-deploy.sh [-h|n|i|e|d|y|s]" "MAGENTA"
	PrintLn "Options:" "GREEN"
	PrintLn "   h     Print this Help." "CYAN"
	PrintLn "   n     Provide Federated API Management Namespace value." "CYAN"
	PrintLn "   i     Provide Federated API Management Instance name." "CYAN"
	PrintLn "   e     Provide APIC Analytics Namespace value." "CYAN"
	PrintLn "   d     Provide APIC Analytics Instance name." "CYAN"
	PrintLn "   y     Enable Dry-Run mode." "CYAN"
	PrintLn "   s     Enable Save Manifest." "CYAN"
}

############################################################
############################################################
# Main program                                             #
############################################################
############################################################

PrintLn "Deploy Federated API Management instance." "YELLOW"

############################################################
# Set default values for variables                         #
############################################################
INST_NAME="fam"
NS_NAME="tools"
DINST_NAME="analytics"
DNS_NAME="tools"
SAVE_MANIFEST="NO"
DRY_RUN="NO"

############################################################
# Process the input options. Add options as needed.        #
############################################################
OPTSTRING=":n:i:e:d:ysh"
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
PressEnter

###################################
# DEPLOY FEDERATED API MANAGEMENT #
###################################
PrintLn "Getting info from CSV..." "BLUE"
SUB_NAME=$(oc get deployment ibm-apiconnect -n openshift-operators -o jsonpath='{.metadata.labels.olm\.owner}')
INST_VER=$(oc get csv $SUB_NAME -n openshift-operators -o json | jq -r '.metadata.annotations."alm-examples" | fromjson | .[] | select(.kind == "FederatedAPIManagementCluster") | .spec.version')
INST_LIC=$(oc get csv $SUB_NAME -n openshift-operators -o json | jq -r '.metadata.annotations."alm-examples" | fromjson | .[] | select(.kind == "FederatedAPIManagementCluster") | .spec.license.license')

PrintLn "Preparing YAML file..." "BLUE"
STACK_HOST="apps."$(oc get dnses.config.openshift.io cluster -o jsonpath='{.spec.baseDomain}')
( echo "cat <<EOF" ; cat instances/common/47-apic-fed-mgmt-instance.yaml ;) | \
    INST_NAME=${INST_NAME} \
	INST_VER=${INST_VER} \
	INST_LIC=${INST_LIC} \
	A7S_NAME=${DINST_NAME} \
	DNS_NAME=${DNS_NAME} \
    STACK_HOST=${STACK_HOST} \
    sh > apic-fed-mgmt-instance.yaml

if [ $DRY_RUN == "YES" ]; then
	PrintLn "Skipping instance deployment. Executed in Dry-Run mode..." "BLUE"
else
	PrintLn "Creating Federated API Management instance..." "BLUE"
	oc apply -f apic-fed-mgmt-instance.yaml -n ${NS_NAME}
fi

if [ $SAVE_MANIFEST == "YES" ]; then
	SaveManifest "apic-fed-mgmt-instance"
fi

PrintLn "Cleaning up temp file..." "BLUE"
rm -f apic-fed-mgmt-instance.yaml

PrintLn "Done! Check progress..." "GREEN"