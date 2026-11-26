/**
 * Retrieves upcoming Scheduled or Rescheduled appointments for a verified Ascend Clinics patient,
 * deterministically flagging any appointment occurring within 24 hours.
 */
public with sharing class AscendGetAppointmentsAction {

    private static final Set<String> ACTIVE_STATUSES = new Set<String>{ 'Scheduled', 'Rescheduled' };
    private static final Integer LATE_CHANGE_WINDOW_HOURS = 24;

    public class Request {
        @InvocableVariable(label='Contact ID' description='Verified Salesforce Contact ID of the patient' required=true)
        public String contactId;
    }

    public class Response {
        @InvocableVariable(label='Is Success' description='True when lookup completed without error')
        public Boolean isSuccess;

        @InvocableVariable(label='Appointment Count' description='Number of upcoming appointments found')
        public Integer appointmentCount;

        @InvocableVariable(label='Appointments Summary' description='Formatted list of upcoming appointments')
        public String appointmentsSummary;

        @InvocableVariable(label='Error Message' description='Technical error message if execution failed')
        public String errorMessage;

        @InvocableVariable(label='Error Type' description='Exception type name if execution failed')
        public String errorType;
    }

    @InvocableMethod(
        label='Get Upcoming Appointments'
        description='Retrieves upcoming Scheduled or Rescheduled appointments for a verified patient.'
        category='Ascend Clinics'
    )
    public static List<Response> getAppointments(List<Request> requests) {
        List<Response> responses = new List<Response>();
        if (requests == null || requests.isEmpty()) {
            return responses;
        }

        Set<Id> contactIds = new Set<Id>();
        for (Request req : requests) {
            if (req != null && String.isNotBlank(req.contactId) && Pattern.matches('[a-zA-Z0-9]{15,18}', req.contactId.trim())) {
                contactIds.add((Id) req.contactId.trim());
            }
        }

        Map<Id, List<Appointment__c>> appointmentsByContactId = new Map<Id, List<Appointment__c>>();
        Datetime currentTimestamp = System.now();
        Datetime lateChangeThreshold = currentTimestamp.addHours(LATE_CHANGE_WINDOW_HOURS);

        try {
            if (!contactIds.isEmpty()) {
                for (Appointment__c appt : [
                    SELECT Id, Name, Contact__c, Appointment_Date_Time__c, Department__c, Doctor__c, Status__c
                    FROM Appointment__c
                    WHERE Contact__c IN :contactIds
                      AND Appointment_Date_Time__c >= :currentTimestamp
                      AND Status__c IN :ACTIVE_STATUSES
                    WITH USER_MODE
                    ORDER BY Appointment_Date_Time__c ASC
                    LIMIT 200
                ]) {
                    if (!appointmentsByContactId.containsKey(appt.Contact__c)) {
                        appointmentsByContactId.put(appt.Contact__c, new List<Appointment__c>());
                    }
                    appointmentsByContactId.get(appt.Contact__c).add(appt);
                }
            }

            for (Request req : requests) {
                Response res = new Response();

                if (req == null || String.isBlank(req.contactId) || !Pattern.matches('[a-zA-Z0-9]{15,18}', req.contactId.trim())) {
                    res.isSuccess = false;
                    res.appointmentCount = 0;
                    res.appointmentsSummary = 'No valid verified patient ID provided.';
                    responses.add(res);
                    continue;
                }

                res.isSuccess = true;
                Id cId = (Id) req.contactId.trim();
                List<Appointment__c> patientAppts = appointmentsByContactId.get(cId);

                if (patientAppts == null || patientAppts.isEmpty()) {
                    res.appointmentCount = 0;
                    res.appointmentsSummary = 'No upcoming appointments found.';
                } else {
                    res.appointmentCount = patientAppts.size();
                    List<String> formattedLines = new List<String>();
                    for (Appointment__c appt : patientAppts) {
                        String formattedDateTime = appt.Appointment_Date_Time__c.format('EEEE, MMM d, yyyy \'at\' h:mm a');
                        Boolean isWithin24Hours = appt.Appointment_Date_Time__c < lateChangeThreshold;
                        String urgencyTag = isWithin24Hours
                            ? ' | Notice: Within 24 hours ($25 late-change fee policy applies)'
                            : '';

                        formattedLines.add(
                            'AppointmentId: ' + appt.Id +
                            ' | Ref: ' + appt.Name +
                            ' | Department: ' + appt.Department__c +
                            ' | Doctor: ' + appt.Doctor__c +
                            ' | Date/Time: ' + formattedDateTime +
                            ' | Status: ' + appt.Status__c +
                            urgencyTag
                        );
                    }
                    res.appointmentsSummary = String.join(formattedLines, '\n');
                }
                responses.add(res);
            }
        } catch (Exception ex) {
            for (Integer i = responses.size(); i < requests.size(); i++) {
                Response errRes = new Response();
                errRes.isSuccess = false;
                errRes.appointmentCount = 0;
                errRes.appointmentsSummary = 'Unable to retrieve appointments due to a system error.';
                errRes.errorMessage = ex.getMessage();
                errRes.errorType = ex.getTypeName();
                responses.add(errRes);
            }
        }

        return responses;
    }
}