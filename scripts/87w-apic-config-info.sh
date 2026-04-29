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
	PrintLn "Syntax: 87k-apic-config-info.sh [-h|n|i|k]" "MAGENTA"
	PrintLn "Options:" "GREEN"
	PrintLn "   h     Print this Help." "CYAN"
	PrintLn "   n     Provide APIC Namespace value." "CYAN"
	PrintLn "   i     Provide API Manager Instance name." "CYAN"
	PrintLn "   k     Provide APIC Admin password." "CYAN"
}

############################################################
############################################################
# Main program                                             #
############################################################
############################################################

PrintLn "Get APIC end points information." "YELLOW"

############################################################
# Set default values for variables                         #
############################################################
INST_NAME="management"
NS_NAME="tools"

APIC_ADMIN_PWD=''

A7S_INST_NAME="analytics"
DP_API_GW_INST_NAME="gwv6"
DP_V5_GW_INST_NAME="gwv5"
DP_NANO_GW_INST_NAME="ngw"
WM_API_GW_INST_NAME="wmapigateway"
CMS_DEV_PORTAL_INST_NAME="portal"
WM_DEV_PORTAL_INST_NAME=" wm-devportal"
FAM_INST_NAME="fam"

############################################################
# Process the input options. Add options as needed.        #
############################################################
OPTSTRING=":n:i:k:h"
# Get the options
while getopts ${OPTSTRING} option; do
	case $option in
		h) # display Help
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
		k) # Update ent key value
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			APIC_ADMIN_PWD=$OPTARG;;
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
ValidateOC
ValidateNS "$NS_NAME" "NOKEY"
#ValidateOpDeployed "datapower"
ValidateOpDeployed "apiconnect"
ValidateInstance "$INST_NAME" "ManagementCluster" "$NS_NAME"
PressEnter

PrintLn "Getting API Manager instance $INST_NAME access info to CMC..." "BLUE"
CMC_URL="https://$(oc get route ${INST_NAME}-admin -n $NS_NAME -o jsonpath='{.spec.host}')"
CMC_ADMIN_PWD=$(oc get secret ${INST_NAME}-admin-secret -n $NS_NAME -o jsonpath={.data.password} | base64 -d)
CMC_NEW_ADMIN_PWD=$(oc get secret ${INST_NAME}-admin-new-pwd -n $NS_NAME --ignore-not-found -o jsonpath={.data.password} | base64 -d)
if [ -z "$CMC_NEW_ADMIN_PWD" ]; then
	if [ ! -z "$APIC_ADMIN_PWD" ]; then
		oc create secret generic ${INST_NAME}-admin-new-pwd -n $NS_NAME --from-literal=password=$APIC_ADMIN_PWD
	fi
else
	if [ "$CMC_NEW_ADMIN_PWD" != "$APIC_ADMIN_PWD" ]; then
		PrintLn "Using stored password for CMC Admin user..." "BLUE"
	fi
	APIC_ADMIN_PWD=$CMC_NEW_ADMIN_PWD
fi

PrintLn "Getting API Manager instance $INST_NAME access info..." "BLUE"
API_MANAGER_URL="https://$(oc get route ${INST_NAME}-api-manager -n $NS_NAME -o jsonpath='{.spec.host}')"
##
PORG_USER_ID=$(oc get secret porg-lur-user-info -n $NS_NAME --ignore-not-found -o jsonpath='{.data.user-id}' | base64 -d)
PORG_USER_PWD=$(oc get secret porg-lur-user-info -n $NS_NAME --ignore-not-found -o jsonpath='{.data.password}' | base64 -d)
###

PrintLn "Getting Analytics instance $A7S_INST_NAME endpoint..." "BLUE"
A7S_AI_URL="https://$(oc get route ${A7S_INST_NAME}-ai-endpoint -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"

PrintLn "Getting DP API Gateway instance $DP_API_GW_INST_NAME endpoints..." "BLUE"
DP_API_GW_MGMT_URL="https://$(oc get route ${DP_API_GW_INST_NAME}-gateway-manager -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"
DP_API_GW_URL="https://$(oc get route ${DP_API_GW_INST_NAME}-gateway -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"

PrintLn "Getting DP v5 Gateway instance $DP_V5_GW_INST_NAME endpoints..." "BLUE"
DP_V5_GW_MGMT_URL="https://$(oc get route ${DP_V5_GW_INST_NAME}-gateway-manager -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"
DP_V5_GW_URL="https://$(oc get route ${DP_V5_GW_INST_NAME}-gateway -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"

PrintLn "Getting DP Nano Gateway instance $DP_NANO_GW_INST_NAME endpoints..." "BLUE"
DP_NANO_GW_MGMT_URL="https://$(oc get route ${DP_NANO_GW_INST_NAME}-mgmt-endpoint -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"
DP_NANO_GW_URL="https://$(oc get route ${DP_NANO_GW_INST_NAME}-nanogw -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"

PrintLn "Getting wM API Gateway instance $WM_API_GW_INST_NAME endpoints..." "BLUE"
WM_API_GW_MGMT_URL="https://$(oc get route ${WM_API_GW_INST_NAME}-mgmt-endpoint -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"
WM_API_GW_URL="https://$(oc get route ${WM_API_GW_INST_NAME}-gateway-endpoint -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"
WM_API_GW_UI_URL="https://$(oc get route ${WM_API_GW_INST_NAME}-ui-endpoint -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"
WM_API_GW_ADMIN_PWD=$(oc get secret ${WM_API_GW_INST_NAME}-admin-secret -n $NS_NAME --ignore-not-found -o jsonpath={.data.password} | base64 -d)

PrintLn "Getting CMS Dev Portal instance $CMS_DEV_PORTAL_INST_NAME endpoints..." "BLUE"
CMS_DEV_PORTAL_MGMT_URL="https://$(oc get route ${CMS_DEV_PORTAL_INST_NAME}-portal-director -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"
CMS_DEV_PORTAL_WEB_URL="https://$(oc get route ${CMS_DEV_PORTAL_INST_NAME}-portal-web -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"

PrintLn "Getting wM Dev Portal instance $WM_DEV_PORTAL_INST_NAME endpoints..." "BLUE"
WM_DEV_PORTAL_MGMT_URL="https://$(oc get route ${WM_DEV_PORTAL_INST_NAME}-devportal-admin -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"
WM_DEV_PORTAL_WEB_URL="https://$(oc get route ${WM_DEV_PORTAL_INST_NAME}-devportal-web -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"

PrintLn "Getting Federated API Management instance $FAM_INST_NAME endpoints..." "BLUE"
FAM_MGMT_URL="https://$(oc get route ${FAM_INST_NAME}-admin-endpoint -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"
FAM_UI_URL="https://$(oc get route ${FAM_INST_NAME}-ui-endpoint -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"

echo
PrintLn "APIC access and config info:" "YELLOW"
PrintLn "APIC Cloud Manager." "GREEN" 
PrintLn "   UI URL: $CMC_URL" "YELLOW" 
PrintLn "   Admin user: admin" "YELLOW"
PrintLn "   Admin temp password: $CMC_ADMIN_PWD" "YELLOW"
if [ ! -z "$APIC_ADMIN_PWD" ]; then
	PrintLn "   Admin password: $APIC_ADMIN_PWD" "YELLOW"
fi
PrintLn "==========" "CYAN"
PrintLn "APIC API Manager." "GREEN" 
PrintLn "   UI URL: $API_MANAGER_URL" "YELLOW"
###
CONFIG_DATA=$(oc get secret porg-lur-users-info -n $NS_NAME --ignore-not-found -o jsonpath='{.data.porg-lur-users-config\.json}')
if [ ! -z "$CONFIG_DATA" ]; then
	echo $CONFIG_DATA | base64 -d > temp-porg-lur-users-info.json
	NUM_USERS=$(jq '.users | length' temp-porg-lur-users-info.json)
	for USER_IND in $(seq 1 $NUM_USERS); do
		PORG_USER_ID=$(jq --argjson i $((USER_IND - 1)) -r '.users[$i].userId' temp-porg-lur-users-info.json)
		PORG_USER_PWD=$(jq --argjson i $((USER_IND - 1)) -r '.users[$i].password' temp-porg-lur-users-info.json)
		PrintLn "   User $USER_IND:" "YELLOW"
		PrintLn "     Id: $PORG_USER_ID" "YELLOW"
		PrintLn "     Password: $PORG_USER_PWD" "YELLOW"
	done
    rm -f temp-porg-lur-users-info.json 
fi
#####
#if [ ! -z "$PORG_USER_ID" ]; then
#	PrintLn "   User id: $PORG_USER_ID" "YELLOW"
#fi
#if [ ! -z "$PORG_USER_PWD" ]; then
#	PrintLn "   User password: $PORG_USER_PWD" "YELLOW"
#fi
#####
PrintLn "==========" "CYAN"
if [[ $A7S_AI_URL != "https://" ]]; then
	PrintLn "Analytics." "GREEN" 
	PrintLn "   Ingestion endpoint: $A7S_AI_URL" "YELLOW"
	PrintLn "==========" "CYAN"
else
	PrintLn "Analytics Sub-system $A7S_INST_NAME in namespace $NS_NAME is not available." "MAGENTA"
	PrintLn "==========" "CYAN"
fi
if [[ $DP_API_GW_MGMT_URL != "https://" ]]; then
	PrintLn "DP API Gateway." "GREEN" 
	PrintLn "   Management endpoint: $DP_API_GW_MGMT_URL" "YELLOW"
	PrintLn "   API endpoint: $DP_API_GW_URL" "YELLOW"
	PrintLn "==========" "CYAN"
else
	PrintLn "DP API Gateway sub-system $DP_API_GW_INST_NAME in namespace $NS_NAME is not available." "MAGENTA"
	PrintLn "==========" "CYAN"
fi
if [[ $DP_V5_GW_MGMT_URL != "https://" ]]; then
	PrintLn "DP v5 Gateway." "GREEN" 
	PrintLn "   Management endpoint: $DP_V5_GW_MGMT_URL" "YELLOW"
	PrintLn "   API endpoint: $DP_V5_GW_URL" "YELLOW"
	PrintLn "==========" "CYAN"
else
	PrintLn "DP v5 Gateway sub-system $DP_V5_GW_INST_NAME in namespace $NS_NAME is not available." "MAGENTA"
	PrintLn "==========" "CYAN"
fi
if [[ $DP_NANO_GW_MGMT_URL != "https://" ]]; then
	DP_NANO_GW_URL="${DP_NANO_GW_URL/wildcard/*}"
	PrintLn "DP Nano Gateway." "GREEN"
	PrintLn "   Management endpoint: $DP_NANO_GW_MGMT_URL" "YELLOW"
	PrintLn "   API endpoint: $DP_NANO_GW_URL" "YELLOW"
	PrintLn "==========" "CYAN"
else
	PrintLn "DP Nano Gateway sub-system $DP_NANO_GW_INST_NAME in namespace $NS_NAME is not available." "MAGENTA"
	PrintLn "==========" "CYAN"
fi
if [[ $WM_API_GW_MGMT_URL != "https://" ]]; then
	PrintLn "wM API Gateway." "GREEN"
	PrintLn "   Management endpoint: $WM_API_GW_MGMT_URL" "YELLOW"
	PrintLn "   API endpoint: $WM_API_GW_URL" "YELLOW"
	PrintLn "   UI endpoint: $WM_API_GW_UI_URL" "YELLOW"
	PrintLn "   Admin user: Administrator" "YELLOW"
	PrintLn "   Admin password: $WM_API_GW_ADMIN_PWD" "YELLOW"
	PrintLn "==========" "CYAN"
else
	PrintLn "wM API Gateway sub-system $WM_API_GW_INST_NAME in namespace $NS_NAME is not available." "MAGENTA"
	PrintLn "==========" "CYAN"
fi
if [[ $CMS_DEV_PORTAL_MGMT_URL != "https://" ]]; then
	PrintLn "CMS Developer Portal." "GREEN"
	PrintLn "   Management endpoint: $CMS_DEV_PORTAL_MGMT_URL" "YELLOW"
	PrintLn "   Website endpoint: $CMS_DEV_PORTAL_WEB_URL" "YELLOW"
	PrintLn "==========" "CYAN"
else
	PrintLn "CMS Developer Portal sub-system $CMS_DEV_PORTAL_INST_NAME in namespace $NS_NAME is not available." "MAGENTA"
	PrintLn "==========" "CYAN"
fi
if [[ $WM_DEV_PORTAL_MGMT_URL != "https://" ]]; then
	PrintLn "wM Developer Portal." "GREEN"
	PrintLn "   Management endpoint: $WM_DEV_PORTAL_MGMT_URL" "YELLOW"
	PrintLn "   Website endpoint: $WM_DEV_PORTAL_WEB_URL" "YELLOW"
	PrintLn "   Admin user: Administrator" "YELLOW"
	PrintLn "   Admin password: manage" "YELLOW"
	PrintLn "==========" "CYAN"
else
	PrintLn "wM Developer Portal sub-system $WM_DEV_PORTAL_INST_NAME in namespace $NS_NAME is not available." "MAGENTA"
	PrintLn "==========" "CYAN"
fi
if [[ $FAM_MGMT_URL != "https://" ]]; then
	PrintLn "Federated API Management." "GREEN"
	PrintLn "   Management endpoint: $FAM_MGMT_URL" "YELLOW"
	PrintLn "   UI endpoint: $FAM_UI_URL" "YELLOW"
	PrintLn "   Admin user: Administrator" "YELLOW"
	PrintLn "   Admin password: manage" "YELLOW"
	PrintLn "==========" "CYAN"
else
	PrintLn "Federated API Management sub-system $FAM_INST_NAME in namespace $NS_NAME is not available." "MAGENTA"
	PrintLn "==========" "CYAN"
fi