/**
 * Centralized factory for creating test records with sensible defaults.
 */
@IsTest
public class TestDataFactory {

    public static List<Contact> createPatients(Integer count, Boolean doInsert) {
        List<Contact> patients = new List<Contact>();
        for (Integer i = 0; i < count; i++) {
            patients.add(new Contact(
                FirstName = 'PatientFirst' + i,
                LastName = 'PatientLast' + i,
                Email = 'patient' + i + '@ascendclinics.example.com',
                Patient_ID__c = 'PAT-TEST-' + String.valueOf(10000 + i),
                Birthdate = Date.newInstance(1985, 6, 15).addDays(Math.mod(i, 365))
            ));
        }
        if (doInsert) {
            insert patients;
        }
        return patients;
    }

    public static Contact createPatient(Boolean doInsert) {
        return createPatients(1, doInsert)[0];
    }

    public static List<Appointment__c> createAppointmentsForPatients(List<Contact> patients, Boolean doInsert) {
        List<Appointment__c> appointments = new List<Appointment__c>();
        Date nextMonday = Date.today().toStartOfWeek().addDays(8);

        for (Integer i = 0; i < patients.size(); i++) {
            appointments.add(new Appointment__c(
                Contact__c = patients[i].Id,
                Appointment_Date_Time__c = Datetime.newInstance(nextMonday, Time.newInstance(10, 0, 0, 0)),
                Department__c = 'Cardiology',
                Doctor__c = 'Dr. Sarah Jenkins',
                Status__c = 'Scheduled'
            ));
        }
        if (doInsert) {
            insert appointments;
        }
        return appointments;
    }
}