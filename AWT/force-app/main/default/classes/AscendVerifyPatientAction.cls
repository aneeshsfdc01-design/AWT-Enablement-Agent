/**
 * Verifies an Ascend Clinics patient using their Patient ID and Date of Birth
 * with case-insensitive Patient ID matching and zero record-existence/PII leakage.
 */
public with sharing class AscendVerifyPatientAction {

    public class Request {
        @InvocableVariable(label='Patient ID' description='Unique Patient ID provided by the user' required=true)
        public String patientId;

        @InvocableVariable(label='Date of Birth' description='Patient date of birth' required=true)
        public Date dateOfBirth;
    }

    public class Response {
        @InvocableVariable(label='Is Success' description='True when execution completes without system error')
        public Boolean isSuccess;

        @InvocableVariable(label='Is Verified' description='True when Patient ID and Date of Birth match an active Contact')
        public Boolean isVerified;

        @InvocableVariable(label='Contact ID' description='Salesforce Contact ID of the verified patient')
        public String contactId;

        @InvocableVariable(label='Patient First Name' description='First name of the verified patient')
        public String patientFirstName;

        @InvocableVariable(label='Message' description='Sanitized verification status message')
        public String message;

        @InvocableVariable(label='Error Message' description='Technical error message if execution failed')
        public String errorMessage;

        @InvocableVariable(label='Error Type' description='Exception type name if execution failed')
        public String errorType;
    }

    @InvocableMethod(
        label='Verify Ascend Patient'
        description='Verifies a patient using Patient ID and Date of Birth.'
        category='Ascend Clinics'
    )
    public static List<Response> verifyPatient(List<Request> requests) {
        List<Response> responses = new List<Response>();
        if (requests == null || requests.isEmpty()) {
            return responses;
        }

        Set<String> normalizedPatientIds = new Set<String>();
        for (Request req : requests) {
            if (req != null && String.isNotBlank(req.patientId)) {
                normalizedPatientIds.add(req.patientId.trim().toUpperCase());
            }
        }

        Map<String, Contact> contactsByPatientId = new Map<String, Contact>();
        try {
            if (!normalizedPatientIds.isEmpty()) {
                for (Contact candidate : [
                    SELECT Id, FirstName, Patient_ID__c, Birthdate
                    FROM Contact
                    WHERE Patient_ID__c IN :normalizedPatientIds
                    WITH USER_MODE
                    LIMIT 200
                ]) {
                    if (String.isNotBlank(candidate.Patient_ID__c)) {
                        contactsByPatientId.put(candidate.Patient_ID__c.trim().toUpperCase(), candidate);
                    }
                }
            }

            for (Request req : requests) {
                Response res = new Response();
                res.isSuccess = true;
                res.isVerified = false;
                res.contactId = '';
                res.patientFirstName = '';

                if (req == null || String.isBlank(req.patientId) || req.dateOfBirth == null) {
                    res.message = 'Both Patient ID and Date of Birth are required for verification.';
                    responses.add(res);
                    continue;
                }

                String lookupKey = req.patientId.trim().toUpperCase();
                Contact matchedContact = contactsByPatientId.get(lookupKey);

                if (matchedContact != null && matchedContact.Birthdate == req.dateOfBirth) {
                    res.isVerified = true;
                    res.contactId = matchedContact.Id;
                    res.patientFirstName = String.isNotBlank(matchedContact.FirstName) ? matchedContact.FirstName : '';
                    res.message = 'Patient identity verified.';
                } else {
                    res.message = 'Verification failed. The details provided did not match our records.';
                }
                responses.add(res);
            }
        } catch (Exception ex) {
            for (Integer i = responses.size(); i < requests.size(); i++) {
                Response errRes = new Response();
                errRes.isSuccess = false;
                errRes.isVerified = false;
                errRes.contactId = '';
                errRes.patientFirstName = '';
                errRes.message = 'Unable to verify patient identity due to a system error.';
                errRes.errorMessage = ex.getMessage();
                errRes.errorType = ex.getTypeName();
                responses.add(errRes);
            }
        }

        return responses;
    }
}
