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
	PrintLn "Syntax: 30a-mailpit-deploy-mail-server.sh [-h]" "MAGENTA"
	PrintLn "Options:" "GREEN"
	PrintLn "   h     Print this Help." "CYAN"
}

############################################################
############################################################
# Main program                                             #
############################################################
############################################################

PrintLn "Deploy MailPit instance." "YELLOW"

############################################################
# Set default values for variables                         #
############################################################
NS="mailpit"

############################################################
# Process the input options. Add options as needed.        #
############################################################
OPTSTRING=":h"
# Get the options
while getopts ${OPTSTRING} option; do
	case $option in
		h) # display Help
			Help
			exit;;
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

PrintLn "Creating $NS namespace..." "BLUE"
if [[ -z "$(oc projects -q | awk -v ns=$NS '$1 == ns {print $1}')" ]]; then
	oc new-project $NS &>/dev/null
	echo "project/$NS created"
else
	PrintLn "Namespace $NS already exists." "GREEN"
fi

MYSTR=$(oc get deployment mailpit -n $NS --ignore-not-found -o jsonpath='{.spec.template.spec.containers[0].env[2].value}')
if [ "$(oc get deployment mailpit -n $NS --ignore-not-found -o jsonpath='{.status.conditions[0].status}')" == "True" ]; then
	PrintLn "Mailpit is already deployed..." "GREEN"
	PrintLn "Getting existing mailpit-admin password..." "BLUE"
	MAILPIT_ADMIN_PWD="${MYSTR##*:}"
else
	if [ ! -z "$MYSTR" ]; then
		PrintLn "Getting existing mailpit-admin password..." "BLUE"
		MAILPIT_ADMIN_PWD="${MYSTR##*:}"
	else
		PrintLn "Generating mailpit-admin password..." "BLUE"
		if [ "$MSYSTEM" != "MINGW64" ]; then
			MAILPIT_ADMIN_PWD=$(uuidgen | tr '[:upper:]' '[:lower:]' | tr -d '-');
		else
			# Windows git bash doesn't have uuidgen in some cases
			MAILPIT_ADMIN_PWD=$(powershell -Command '[guid]::NewGuid().ToString()' | tr '[:upper:]' '[:lower:]' | tr -d '-');
		fi
	fi

	PrintLn "Preparing mailpit deployment manifest..." "BLUE"
	( echo "cat <<EOF" ; cat resources/30a-mailpit-deployment.yaml ;) | \
	MAILPIT_ADMIN_PWD=${MAILPIT_ADMIN_PWD} \
	sh > mailpit-deployment.yaml

	PrintLn "Deploying mailpit server..." "BLUE"
	oc apply -f mailpit-deployment.yaml

	PrintLn "Waiting for mailpit server to be ready..." "BLUE"
	while ! oc wait --for=jsonpath='{.status.conditions[0].status}'=True \
		deployment/mailpit -n $NS 2>/dev/null; do 
		sleep 5
	done
fi

PrintLn "Creating mailpit services and route..." "BLUE"
oc apply -f resources/30b-mailpit-services.yaml 
oc apply -f resources/30c-mailpit-route.yaml

PrintLn "Saving mailpit admin credentils..." "BLUE"
oc create secret generic jgr-mailpit -n $NS --from-literal=username="mailpit-admin" --from-literal=password="${MAILPIT_ADMIN_PWD}" 

MAILPIT_URL=$(oc get route mailpit-ui -n mailpit -o jsonpath='{.status.ingress[0].host}')
PrintLn "MailPit URL is: http://${MAILPIT_URL}" "CYAN"
PrintLn "Password for mailpit-admin is: ${MAILPIT_ADMIN_PWD}" "CYAN"
PrintLn "INFO: Write down this information to access MailPit later on once it is ready." "YELLOW"
PressEnter

PrintLn "Cleaning up temp files..." "BLUE"
rm -f mailpit-deployment.yaml

PrintLn "Done! MailPit has been deployed..." "GREEN"