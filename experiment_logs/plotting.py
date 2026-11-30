import json
import os
import numpy as np
import matplotlib.pyplot as plt
import csv
from collections import defaultdict
"""
High temp humidity (73) produces steeper exponential decline
90C and lower ca 60% humidity

Lower temp humidity (55) produces less steep decline and at 20% flattens out
90C and above ca 90% inital humidity
"""
def smooth_data(data, alpha=0.2):
    """Applies exponential smoothing to a list of data."""
    if not data:
        return []
    smoothed_data = [data[0]]
    for i in range(1, len(data)):
        smoothed_value = data[i] * alpha + smoothed_data[i - 1] * (1 - alpha)
        smoothed_data.append(smoothed_value)
    return smoothed_data

def extract_data_from_json(json_file, data_category, expected_start_time, time_margin=1, expected_init_tempHum=73.0, tempHum_margin=35.0, phase_time_minimum=900):
    """
    Extracts raw data from a JSON file based on data category and blower status,
    ensuring that the drying phase starts within the specified time margin
    and the first "Temperature Humidity" entry is within an expected range.
    """
    data_arr = []
    time_arr = []
    blower_on = False  # Track when the blower drying unit turns on
    actual_start_time = None
    is_init_tempHum = True  # To check only the first "Temperature Humidity" entry


    with open(json_file) as f:
        data = json.load(f)

    for entry in data['Logs']:
        # Detect start time of drying phase
        if entry['name'] == "Phase type" and entry['value'] == "Drying" and actual_start_time is None:
            actual_start_time = (entry['tick'] / 1000) / 60  # Convert ticks to minutes

        # Start collecting data only if blower is on and we are within the start time margin
        if actual_start_time is not None:
            if abs(actual_start_time - expected_start_time) > time_margin:
                print(f"Skipping {json_file}: Drying phase starts at {actual_start_time:.2f} minutes, "
                      f"outside the allowed margin.")
                return None, None  # Skip this file if start time is out of bounds

            if blower_on and entry['name'] == data_category and float(entry['value']) <= 0:
                print(f"Skipping {json_file}: Zero measurement detected after drying start.")
                return None, None

            # Check the first "Temperature Humidity" entry after drying starts
            if blower_on and entry['name'] == "Phase time":
                if float(entry['value']) < phase_time_minimum :
                    print(f"Skipping {json_file}: Drying too short")
                    return None, None  # Skip this file if initial Temperature Humidity is out of bounds
               
            # Check the first "Temperature Humidity" entry after drying starts
            if blower_on and entry['name'] == "Temperature Humidity" and is_init_tempHum:
                if abs(float(entry['value']) - expected_init_tempHum) > tempHum_margin:
                    print(f"Skipping {json_file}: Temperature Humidity outside expected range")
                    return None, None  # Skip this file if initial Temperature Humidity is out of bounds
                is_init_tempHum = False  # Only check the first entry

            # Collect data for the specified category
            if blower_on and entry['name'] == data_category:
                data_arr.append(float(entry['value']))
                time_arr.append((entry['tick'] / 1000) / 60)  # Convert ticks to minutes

        # Set blower_on flag once drying phase has been confirmed within time range
        if actual_start_time is not None and not blower_on:
            blower_on = True


    SMOOTHING=False
    if SMOOTHING:
        smoothed_data=smooth_data(data_arr)
        return time_arr if smoothed_data else None, smoothed_data if smoothed_data else None
    else:
        return time_arr if data_arr else None, data_arr if data_arr else None

def process_folder(folder_path, data_category, expected_start_time, time_margin=1):
    """
    Processes all JSON files in the folder to calculate median, min, and max curves.
    Only includes files where the drying phase starts within the allowed time margin.
    """
    all_data = []
    all_time_data = []
    files_used=0
    # Load and process each JSON file in the folder
    for filename in os.listdir(folder_path):
        if filename.endswith('.json'):
            json_file = os.path.join(folder_path, filename)
            time_arr, data_arr = extract_data_from_json(json_file, data_category, expected_start_time, time_margin)
            if data_arr:
                files_used+=1
                all_data.append(data_arr)
                all_time_data.append(time_arr)

    if not all_data:
        print(f"No data found for category '{data_category}' in any file.")
        return

    print(f"Files considered: {files_used}")
    # Ensure all data arrays are the same length by truncating to the shortest length
    min_length = min(len(data) for data in all_data)
    trimmed_data = [data[:min_length] for data in all_data]

    # Calculate median, minimum, and maximum values at each time point
    median_curve = np.median(trimmed_data, axis=0)

    # Detect and remove outliers for each time point
    def remove_outliers(data_matrix):
        """
        Removes outliers from the data matrix using the IQR method.
        """
        clean_data = []
        for values_at_time in zip(*data_matrix):  # Transpose to work column by column
            q1 = np.percentile(values_at_time, 25)
            q3 = np.percentile(values_at_time, 75)
            iqr = q3 - q1
            lower_bound = q1 - 1.5 * iqr
            upper_bound = q3 + 1.5 * iqr
            clean_values = [v for v in values_at_time if lower_bound <= v <= upper_bound]
            clean_data.append(clean_values)
        return clean_data

    #cleaned_data = remove_outliers(trimmed_data)



    # Use the time array from the first file for consistent x-axis
    time_arr = all_time_data[0][:min_length]
    time_arr_zeroed = [t - time_arr[0] for t in time_arr]

    # Plot all curves from trimmed_data with translucency
    for curve in trimmed_data:
        plt.plot(time_arr_zeroed, curve, color="gray", alpha=0.5)

    # Plot the median curve in full color
    plt.plot(time_arr_zeroed, median_curve, label="Median", color="blue")

    plt.title(f"All Curves and Median Curve for {data_category}")
    plt.xlabel("Time (min)")
    plt.ylabel("Humidity (%)")
    plt.legend()
    plt.xlim([0, 9])
    plt.ylim([0, 100])
    plt.show()



    # Export median curve to CSV
    
    #export_median_to_csv(time_arr_zeroed, median_curve, data_category)

def export_median_to_csv(time_arr, median_curve, data_category, output_file="tempH_median_min830.csv"):
    """
    Exports the median curve data to a CSV file, ensuring unique time stamps.
    """
    # Combine time and median values into a dictionary for unique time stamps
    grouped_data = defaultdict(list)
    for time, value in zip(time_arr, median_curve):
        grouped_data[time].append(value)

    # Average values for each unique time stamp
    unique_data = [(time, np.mean(values)) for time, values in sorted(grouped_data.items())]

    # Write the unique data to a CSV file
    with open(output_file, mode='w', newline='') as csvfile:
        writer = csv.writer(csvfile)
        writer.writerow(["Time_minutes", f"Temp_Median"])  # Header row
        for time, value in unique_data:
            writer.writerow([time, value])

    print(f"Median curve data exported to {output_file}")


# Usage example:
folder_path = "all_logs"
data_category = "Humidity"
expected_start_time = 13.6  # Expected start time for drying phase in minutes
time_margin = 1.5  # Allowed margin in minutes

process_folder(folder_path, data_category, expected_start_time, time_margin)

