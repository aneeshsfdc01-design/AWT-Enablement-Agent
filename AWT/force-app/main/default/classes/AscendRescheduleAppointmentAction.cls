public with sharing class AscendRescheduleAppointmentAction {

    private static final Integer MAX_DAYS_AHEAD = 30;
    private static final Integer OPEN_HOUR = 9;
    private static final Integer CLOSE_HOUR = 17;
    private static final Integer SAT_OPEN_HOUR = 10;
    private static final Integer SAT_CLOSE_HOUR = 14;
    private static final String STATUS_RESCHEDULED = 'Rescheduled';
    private static final Pattern RECORD_ID_PATTERN = Pattern.compile('[a-zA-Z0-9]{15,18}');

    public class Request {
        @InvocableVariable(label='Contact ID' description='Verified Salesforce Contact ID of the patient' required=true)
        public String contactId;

        @InvocableVariable(label='Appointment ID' description='18-character Salesforce ID of the Appointment record' required=true)
        public String appointmentId;

        @InvocableVariable(label='New Date/Time' description='Requested new appointment Date/Time' required=true)
        public Datetime newDateTime;
    }

    public class Response {
        @InvocableVariable(label='Is Success' description='True if the appointment was rescheduled successfully')
        public Boolean isSuccess;

        @InvocableVariable(label='Message' description='Confirmation or business rule rejection message')
        public String message;

        @InvocableVariable(label='Error Message' description='Technical error message if DML failed')
        public String errorMessage;

        @InvocableVariable(label='Error Type' description='Exception type name if DML failed')
        public String errorType;
    }

    @InvocableMethod(
        label='Reschedule Appointment'
        description='Reschedules an appointment to a weekday slot (Mon-Fri 9 AM-5 PM) or 2nd/4th Saturday slot (10 AM-2 PM) within the next 30 days.'
        category='Ascend Clinics'
    )
    public static List<Response> reschedule(List<Request> requests) {
        List<Response> responses = new List<Response>();
        if (requests == null || requests.isEmpty()) {
            return responses;
        }

        Set<Id> appointmentIds = new Set<Id>();
        for (Request req : requests) {
            if (req != null && isValidId(req.appointmentId)) {
                appointmentIds.add((Id) req.appointmentId.trim());
            }
        }

        Map<Id, Appointment__c> appointmentsById = new Map<Id, Appointment__c>();
        if (!appointmentIds.isEmpty()) {
            for (Appointment__c appt : [
                SELECT Id, Name, Contact__c, Appointment_Date_Time__c, Department__c, Doctor__c, Status__c
                FROM Appointment__c
                WHERE Id IN :appointmentIds
                WITH USER_MODE
                LIMIT 200
            ]) {
                appointmentsById.put(appt.Id, appt);
            }
        }

        Datetime currentTimestamp = System.now();
        Datetime maxAllowedTimestamp = currentTimestamp.addDays(MAX_DAYS_AHEAD);

        List<Appointment__c> recordsToUpdate = new List<Appointment__c>();
        List<Integer> updateResponseIndices = new List<Integer>();

        for (Integer i = 0; i < requests.size(); i++) {
            Request req = requests[i];
            Response res = new Response();
            res.isSuccess = false;

            if (req == null || !isValidId(req.contactId) || !isValidId(req.appointmentId) || req.newDateTime == null) {
                res.message = 'Valid Contact ID, Appointment ID, and New Date/Time are required.';
                responses.add(res);
                continue;
            }

            Datetime localSlot = Datetime.newInstance(
                req.newDateTime.yearGmt(),
                req.newDateTime.monthGmt(),
                req.newDateTime.dayGmt(),
                req.newDateTime.hourGmt(),
                req.newDateTime.minuteGmt(),
                0
            );

            if (localSlot <= currentTimestamp) {
                res.message = 'The requested appointment time must be in the future.';
                responses.add(res);
                continue;
            }
            if (localSlot > maxAllowedTimestamp) {
                res.message = 'Appointments can only be rescheduled within the next 30 days.';
                responses.add(res);
                continue;
            }

            Integer isoDayOfWeek = Integer.valueOf(localSlot.format('u'));
            Integer requestedHour = localSlot.hour();
            Integer requestedMinute = localSlot.minute();

            if (isoDayOfWeek == 7) {
                res.message = 'Ascend Clinics is closed on Sundays. Please choose a weekday (Monday-Friday, 9:00 AM-5:00 PM) or a 2nd/4th Saturday (10:00 AM-2:00 PM).';
                responses.add(res);
                continue;
            }

            if (isoDayOfWeek == 6) {
                Integer nthSaturdayOfMonth = ((localSlot.day() - 1) / 7) + 1;
                if (nthSaturdayOfMonth != 2 && nthSaturdayOfMonth != 4) {
                    res.message = 'Ascend Clinics is only open on the 2nd and 4th Saturday of each month (10:00 AM-2:00 PM). Please choose another valid date.';
                    responses.add(res);
                    continue;
                }
                if (requestedHour < SAT_OPEN_HOUR || requestedHour > SAT_CLOSE_HOUR || (requestedHour == SAT_CLOSE_HOUR && requestedMinute > 0)) {
                    res.message = 'Saturday appointments on the 2nd and 4th Saturday must be scheduled between 10:00 AM and 2:00 PM.';
                    responses.add(res);
                    continue;
                }
            } else {
                if (requestedHour < OPEN_HOUR || requestedHour > CLOSE_HOUR || (requestedHour == CLOSE_HOUR && requestedMinute > 0)) {
                    res.message = 'Weekday appointments must be scheduled between 9:00 AM and 5:00 PM.';
                    responses.add(res);
                    continue;
                }
            }

            Id targetApptId = (Id) req.appointmentId.trim();
            Id verifiedContactId = (Id) req.contactId.trim();
            Appointment__c targetAppt = appointmentsById.get(targetApptId);

            if (targetAppt == null || targetAppt.Contact__c != verifiedContactId) {
                res.message = 'The specified appointment was not found for your patient record.';
                responses.add(res);
                continue;
            }

            if (targetAppt.Status__c != 'Scheduled' && targetAppt.Status__c != 'Rescheduled') {
                res.message = 'Only upcoming Scheduled or Rescheduled appointments can be rescheduled.';
                responses.add(res);
                continue;
            }
            if (targetAppt.Appointment_Date_Time__c < currentTimestamp) {
                res.message = 'Past appointments cannot be rescheduled. Please contact our front desk to book a new visit.';
                responses.add(res);
                continue;
            }

            if (targetAppt.Appointment_Date_Time__c == localSlot) {
                res.isSuccess = true;
                res.message = 'Your ' + targetAppt.Department__c + ' appointment (' + targetAppt.Name + ') with ' +
                    targetAppt.Doctor__c + ' is already scheduled for ' +
                    localSlot.format('EEEE, MMM d, yyyy \'at\' h:mm a') + '. No changes were needed.';
                responses.add(res);
                continue;
            }

            Boolean isWithin24Hours = targetAppt.Appointment_Date_Time__c < currentTimestamp.addHours(24);
            String lateFeeNote = isWithin24Hours
                ? ' Please note: Because this change was made within 24 hours of your original appointment time, a $25 late-change fee may apply unless waived for urgent circumstances.'
                : '';

            targetAppt.Appointment_Date_Time__c = localSlot;
            targetAppt.Status__c = STATUS_RESCHEDULED;

            recordsToUpdate.add(targetAppt);
            updateResponseIndices.add(i);
            res.message = lateFeeNote;
            responses.add(res);
        }

        if (!recordsToUpdate.isEmpty()) {
            applyAppointmentUpdates(recordsToUpdate, updateResponseIndices, responses);
        }

        return responses;
    }

    private static void applyAppointmentUpdates(
        List<Appointment__c> recordsToUpdate,
        List<Integer> updateResponseIndices,
        List<Response> responses
    ) {
        try {
            List<Database.SaveResult> saveResults = Database.update(recordsToUpdate, false, AccessLevel.USER_MODE);
            for (Integer j = 0; j < saveResults.size(); j++) {
                Response res = responses[updateResponseIndices[j]];
                Appointment__c updatedAppt = recordsToUpdate[j];

                if (saveResults[j].isSuccess()) {
                    String lateFeeNote = String.isNotBlank(res.message) ? res.message : '';
                    res.isSuccess = true;
                    res.message = 'Your ' + updatedAppt.Department__c + ' appointment (' + updatedAppt.Name + ') with ' +
                        updatedAppt.Doctor__c + ' has been rescheduled to ' +
                        updatedAppt.Appointment_Date_Time__c.format('EEEE, MMM d, yyyy \'at\' h:mm a') + '.' + lateFeeNote;
                } else {
                    res.isSuccess = false;
                    res.message = 'Unable to reschedule your appointment due to a system validation error.';
                    List<String> errMsgs = new List<String>();
                    for (Database.Error err : saveResults[j].getErrors()) {
                        errMsgs.add(err.getStatusCode() + ': ' + err.getMessage());
                    }
                    res.errorMessage = String.join(errMsgs, '; ');
                    res.errorType = 'DmlException';
                }
            }
        } catch (Exception ex) {
            for (Integer idx : updateResponseIndices) {
                Response res = responses[idx];
                res.isSuccess = false;
                res.message = 'Unable to reschedule your appointment due to a system error.';
                res.errorMessage = ex.getMessage();
                res.errorType = ex.getTypeName();
            }
        }
    }

    private static Boolean isValidId(String rawId) {
        return String.isNotBlank(rawId) && RECORD_ID_PATTERN.matcher(rawId.trim()).matches();
    }
}
