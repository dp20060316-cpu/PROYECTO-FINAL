package edu.uta.campus;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

@SpringBootApplication(scanBasePackages = "edu.uta")
public class CampusServiceApplication {
    public static void main(String[] args) {
        SpringApplication.run(CampusServiceApplication.class, args);
    }
}
